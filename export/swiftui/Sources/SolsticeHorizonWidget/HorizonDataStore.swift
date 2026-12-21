import AppIntents
import Foundation
import WidgetKit

// MARK: - App Group Cache & Lens Persistence

public actor HorizonDataStore {
    public static let shared = HorizonDataStore()
    public static let appGroupID = "group.com.coreos.solsticehorizon"

    private let cacheKey = "solstice_horizon_snapshot_v1"
    private let lensKey = "solstice_horizon_lens_v1"

    private var defaults: UserDefaults {
        UserDefaults(suiteName: Self.appGroupID) ?? .standard
    }

    public nonisolated func currentLens() -> TelemetryLens {
        let defaults = UserDefaults(suiteName: Self.appGroupID) ?? .standard
        if let raw = defaults.string(forKey: lensKey), let lens = TelemetryLens(rawValue: raw) {
            return lens
        }
        return .atmosphere
    }

    public nonisolated func setLens(_ lens: TelemetryLens) {
        let defaults = UserDefaults(suiteName: Self.appGroupID) ?? .standard
        defaults.set(lens.rawValue, forKey: lensKey)
    }

    public nonisolated func cycleLens() -> TelemetryLens {
        let next = currentLens().next
        setLens(next)
        return next
    }

    public func loadCachedSnapshot() -> HorizonSnapshot? {
        guard let data = defaults.data(forKey: cacheKey) else { return nil }
        return try? JSONDecoder().decode(HorizonSnapshot.self, from: data)
    }

    public func saveSnapshot(_ snapshot: HorizonSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: cacheKey)
        }
    }

    /// Fetches live weather + solar + US AQI from Open-Meteo (zero API keys required).
    public func fetchLiveSnapshot(
        locationName: String = "Kansas City",
        latitude: Double = 39.0997,
        longitude: Double = -94.5786,
        timeZoneID: String = "America/Chicago"
    ) async -> HorizonSnapshot {
        let encodedTZ = timeZoneID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "auto"
        let forecastURLString = "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,pressure_msl,uv_index,is_day&hourly=temperature_2m,precipitation_probability,weather_code,pressure_msl&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max&temperature_unit=fahrenheit&wind_speed_unit=mph&timezone=\(encodedTZ)&forecast_days=2"
        let aqiURLString = "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=\(latitude)&longitude=\(longitude)&current=us_aqi&timezone=\(encodedTZ)"

        guard let forecastURL = URL(string: forecastURLString),
              let aqiURL = URL(string: aqiURLString) else {
            return loadCachedSnapshot() ?? HorizonSnapshot.winterSolsticeFallback(locationName: locationName, latitude: latitude, longitude: longitude)
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        let session = URLSession(configuration: config)

        do {
            async let forecastTask = session.data(from: forecastURL)
            async let aqiTask = session.data(from: aqiURL)

            let (forecastData, forecastResp) = try await forecastTask
            guard let http = forecastResp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }

            let forecast = try JSONDecoder().decode(OpenMeteoForecastResponse.self, from: forecastData)

            var usAqi = 28
            if let (aqiData, aqiResp) = try? await aqiTask,
               let aqiHttp = aqiResp as? HTTPURLResponse,
               (200..<300).contains(aqiHttp.statusCode),
               let parsedAqi = try? JSONDecoder().decode(OpenMeteoAirQualityResponse.self, from: aqiData),
               let val = parsedAqi.current.us_aqi {
                usAqi = val
            }

            let snapshot = buildSnapshot(
                from: forecast,
                usAqi: usAqi,
                locationName: locationName,
                latitude: latitude,
                longitude: longitude,
                timeZoneID: timeZoneID
            )
            saveSnapshot(snapshot)
            return snapshot
        } catch {
            if let cached = loadCachedSnapshot() {
                return cached
            }
            return HorizonSnapshot.winterSolsticeFallback(
                locationName: locationName,
                latitude: latitude,
                longitude: longitude
            )
        }
    }

    private func buildSnapshot(
        from response: OpenMeteoForecastResponse,
        usAqi: Int,
        locationName: String,
        latitude: Double,
        longitude: Double,
        timeZoneID: String
    ) -> HorizonSnapshot {
        let now = Date()
        let tz = TimeZone(identifier: timeZoneID) ?? .current
        let isoParser = DateFormatter()
        isoParser.locale = Locale(identifier: "en_US_POSIX")
        isoParser.timeZone = tz
        isoParser.dateFormat = "yyyy-MM-dd'T'HH:mm"

        let hourFmt = DateFormatter()
        hourFmt.locale = Locale(identifier: "en_US_POSIX")
        hourFmt.timeZone = tz
        hourFmt.dateFormat = "ha"

        let sunrise = response.daily.sunrise.first.flatMap { isoParser.date(from: $0) }
            ?? now.addingTimeInterval(-14400)
        let sunset = response.daily.sunset.first.flatMap { isoParser.date(from: $0) }
            ?? now.addingTimeInterval(14400)

        let totalDay = max(1, sunset.timeIntervalSince(sunrise))
        let elapsed = now.timeIntervalSince(sunrise)
        let progress = max(0.0, min(1.0, elapsed / totalDay))
        let phase = HorizonSnapshot.computeDayPhase(now: now, sunrise: sunrise, sunset: sunset)

        let durH = Int(totalDay) / 3600
        let durM = (Int(totalDay) % 3600) / 60
        let durationText = "\(durH)h \(durM)m"

        let remaining = sunset.timeIntervalSince(now)
        let remainingText: String
        if elapsed < 0 {
            let untilSr = Int(-elapsed)
            remainingText = "Rise in \(untilSr / 3600)h \((untilSr % 3600) / 60)m"
        } else if remaining > 0 {
            let hrs = Int(remaining) / 3600
            let mins = (Int(remaining) % 3600) / 60
            remainingText = hrs > 0 ? "\(hrs)h \(mins)m left" : "\(mins)m to sunset"
        } else {
            remainingText = "After sunset"
        }

        // Build next 12 hourly points starting from current hour
        var points: [HourlyForecastPoint] = []
        var pressureTrend: PressureTrend = .steady
        for idx in 0..<response.hourly.time.count {
            guard let dt = isoParser.date(from: response.hourly.time[idx]) else { continue }
            if dt >= now.addingTimeInterval(-1800) && points.count < 12 {
                let label = hourFmt.string(from: dt).replacingOccurrences(of: "AM", with: "A").replacingOccurrences(of: "PM", with: "P")
                points.append(
                    HourlyForecastPoint(
                        date: dt,
                        hourLabel: label,
                        temperatureF: response.hourly.temperature_2m[idx],
                        precipProbability: response.hourly.precipitation_probability[idx] ?? 0,
                        weatherCode: response.hourly.weather_code[idx]
                    )
                )
                if points.count == 1, let pressures = response.hourly.pressure_msl, idx >= 3 {
                    let delta = pressures[idx] - pressures[idx - 3]
                    if delta >= 1.0 { pressureTrend = .rising }
                    else if delta <= -1.0 { pressureTrend = .falling }
                    else { pressureTrend = .steady }
                }
            }
        }

        let isDay = response.current.is_day == 1
        let meta = HorizonSnapshot.weatherMeta(code: response.current.weather_code, isDay: isDay)

        return HorizonSnapshot(
            locationName: locationName,
            latitude: latitude,
            longitude: longitude,
            fetchedAt: now,
            isLive: true,
            temperatureF: response.current.temperature_2m,
            feelsLikeF: response.current.apparent_temperature,
            highF: response.daily.temperature_2m_max.first ?? response.current.temperature_2m,
            lowF: response.daily.temperature_2m_min.first ?? response.current.temperature_2m,
            weatherCode: response.current.weather_code,
            conditionLabel: meta.label,
            sfSymbol: meta.symbol,
            windSpeedMph: response.current.wind_speed_10m,
            windDirectionDeg: response.current.wind_direction_10m,
            windCardinal: HorizonSnapshot.cardinalDirection(from: response.current.wind_direction_10m),
            uvIndex: response.current.uv_index,
            uvMax: response.daily.uv_index_max.first ?? response.current.uv_index,
            pressureHpa: response.current.pressure_msl,
            pressureTrend: pressureTrend,
            usAqi: usAqi,
            aqiCategory: HorizonSnapshot.aqiLabel(for: usAqi),
            sunrise: sunrise,
            sunset: sunset,
            solarProgress: progress,
            dayPhase: phase,
            daylightRemainingText: remainingText,
            daylightDurationText: durationText,
            hourly: points.isEmpty ? HorizonSnapshot.winterSolsticeFallback().hourly : points
        )
    }
}

// MARK: - Widget Configuration & Interactive AppIntents

public struct HorizonConfigIntent: WidgetConfigurationIntent {
    public static var title: LocalizedStringResource = "Solstice Horizon Location"
    public static var description = IntentDescription("Configure city name and coordinates for live Open-Meteo atmospheric data.")

    @Parameter(title: "City Name", default: "Kansas City")
    public var locationName: String

    @Parameter(title: "Latitude", default: 39.0997)
    public var latitude: Double

    @Parameter(title: "Longitude", default: -94.5786)
    public var longitude: Double

    public init() {}

    public init(locationName: String, latitude: Double, longitude: Double) {
        self.locationName = locationName
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct CycleTelemetryLensIntent: AppIntent {
    public static var title: LocalizedStringResource = "Cycle Telemetry Lens"
    public static var description = IntentDescription("Switches between Atmosphere, Solar Arc, and Air & Wind telemetry views.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = HorizonDataStore.shared.cycleLens()
        WidgetCenter.shared.reloadTimelines(ofKind: "SolsticeHorizonWidget")
        return .result()
    }
}

public struct SelectTelemetryLensIntent: AppIntent {
    public static var title: LocalizedStringResource = "Select Telemetry Lens"

    @Parameter(title: "Lens")
    public var lensRawValue: String

    public init() {
        self.lensRawValue = TelemetryLens.atmosphere.rawValue
    }

    public init(lens: TelemetryLens) {
        self.lensRawValue = lens.rawValue
    }

    public func perform() async throws -> some IntentResult {
        if let lens = TelemetryLens(rawValue: lensRawValue) {
            HorizonDataStore.shared.setLens(lens)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "SolsticeHorizonWidget")
        return .result()
    }
}

public struct RefreshHorizonIntent: AppIntent {
    public static var title: LocalizedStringResource = "Refresh Horizon Data"
    public static var description = IntentDescription("Forces an immediate atmospheric and solar data refresh.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        _ = await HorizonDataStore.shared.fetchLiveSnapshot()
        WidgetCenter.shared.reloadTimelines(ofKind: "SolsticeHorizonWidget")
        return .result()
    }
}

// MARK: - Timeline Entry & Provider

public struct HorizonEntry: TimelineEntry {
    public let date: Date
    public let snapshot: HorizonSnapshot
    public let activeLens: TelemetryLens

    public init(date: Date, snapshot: HorizonSnapshot, activeLens: TelemetryLens) {
        self.date = date
        self.snapshot = snapshot
        self.activeLens = activeLens
    }
}

public struct HorizonTimelineProvider: AppIntentTimelineProvider {
    public typealias Entry = HorizonEntry
    public typealias Intent = HorizonConfigIntent

    public init() {}

    public func placeholder(in context: Context) -> HorizonEntry {
        HorizonEntry(
            date: Date(),
            snapshot: .winterSolsticeFallback(),
            activeLens: .atmosphere
        )
    }

    public func snapshot(for configuration: HorizonConfigIntent, in context: Context) async -> HorizonEntry {
        let lens = HorizonDataStore.shared.currentLens()
        if context.isPreview {
            return HorizonEntry(
                date: Date(),
                snapshot: .winterSolsticeFallback(
                    locationName: configuration.locationName,
                    latitude: configuration.latitude,
                    longitude: configuration.longitude
                ),
                activeLens: lens
            )
        }
        let snap = await HorizonDataStore.shared.fetchLiveSnapshot(
            locationName: configuration.locationName,
            latitude: configuration.latitude,
            longitude: configuration.longitude
        )
        return HorizonEntry(date: Date(), snapshot: snap, activeLens: lens)
    }

    public func timeline(for configuration: HorizonConfigIntent, in context: Context) async -> Timeline<HorizonEntry> {
        let snap = await HorizonDataStore.shared.fetchLiveSnapshot(
            locationName: configuration.locationName,
            latitude: configuration.latitude,
            longitude: configuration.longitude
        )
        let lens = HorizonDataStore.shared.currentLens()
        let now = Date()
        let entry = HorizonEntry(date: now, snapshot: snap, activeLens: lens)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        return Timeline(entries: [entry], policy: .after(nextRefresh))
    }
}

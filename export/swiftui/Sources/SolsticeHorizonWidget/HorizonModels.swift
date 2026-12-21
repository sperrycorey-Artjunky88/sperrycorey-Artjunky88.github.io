import Foundation

// MARK: - Interactive Telemetry Lens

public enum TelemetryLens: String, CaseIterable, Codable, Sendable {
    case atmosphere
    case solar
    case airWind

    public var label: String {
        switch self {
        case .atmosphere: return "ATMOS"
        case .solar: return "SOLAR"
        case .airWind: return "AIR"
        }
    }

    public var fullTitle: String {
        switch self {
        case .atmosphere: return "Atmosphere"
        case .solar: return "Solar Arc"
        case .airWind: return "Air & Wind"
        }
    }

    public var next: TelemetryLens {
        switch self {
        case .atmosphere: return .solar
        case .solar: return .airWind
        case .airWind: return .atmosphere
        }
    }
}

// MARK: - Atmospheric Day Phase

public enum DayPhase: String, Codable, Sendable {
    case dawn
    case day
    case golden
    case dusk
    case night

    public var label: String {
        switch self {
        case .dawn: return "DAWN"
        case .day: return "DAYLIGHT"
        case .golden: return "GOLDEN HOUR"
        case .dusk: return "TWILIGHT"
        case .night: return "NIGHT"
        }
    }
}

// MARK: - Pressure Trend

public enum PressureTrend: String, Codable, Sendable {
    case rising
    case steady
    case falling

    public var symbol: String {
        switch self {
        case .rising: return "↗"
        case .steady: return "→"
        case .falling: return "↘"
        }
    }

    public var label: String {
        switch self {
        case .rising: return "Rising"
        case .steady: return "Steady"
        case .falling: return "Falling"
        }
    }
}

// MARK: - Hourly Point

public struct HourlyForecastPoint: Codable, Hashable, Identifiable, Sendable {
    public var id: Date { date }
    public let date: Date
    public let hourLabel: String
    public let temperatureF: Double
    public let precipProbability: Int
    public let weatherCode: Int

    public init(date: Date, hourLabel: String, temperatureF: Double, precipProbability: Int, weatherCode: Int) {
        self.date = date
        self.hourLabel = hourLabel
        self.temperatureF = temperatureF
        self.precipProbability = precipProbability
        self.weatherCode = weatherCode
    }
}

// MARK: - Horizon Snapshot (Widget State)

public struct HorizonSnapshot: Codable, Sendable {
    public let locationName: String
    public let latitude: Double
    public let longitude: Double
    public let fetchedAt: Date
    public let isLive: Bool

    public let temperatureF: Double
    public let feelsLikeF: Double
    public let highF: Double
    public let lowF: Double
    public let weatherCode: Int
    public let conditionLabel: String
    public let sfSymbol: String

    public let windSpeedMph: Double
    public let windDirectionDeg: Double
    public let windCardinal: String

    public let uvIndex: Double
    public let uvMax: Double

    public let pressureHpa: Double
    public let pressureTrend: PressureTrend

    public let usAqi: Int
    public let aqiCategory: String

    public let sunrise: Date
    public let sunset: Date
    public let solarProgress: Double // 0.0 (sunrise) -> 1.0 (sunset), clamped
    public let dayPhase: DayPhase
    public let daylightRemainingText: String
    public let daylightDurationText: String

    public let hourly: [HourlyForecastPoint]

    public var uvLabel: String {
        switch uvIndex {
        case ..<3: return "Low"
        case ..<6: return "Mod"
        case ..<8: return "High"
        case ..<11: return "V.High"
        default: return "Extreme"
        }
    }

    public static func cardinalDirection(from degrees: Double) -> String {
        let dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let norm = ((degrees.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
        let idx = Int((norm + 22.5) / 45.0) % 8
        return dirs[idx]
    }

    public static func aqiLabel(for aqi: Int) -> String {
        switch aqi {
        case ..<51: return "Good"
        case ..<101: return "Mod"
        case ..<151: return "Sens"
        case ..<201: return "Unhealthy"
        default: return "Hazard"
        }
    }

    public static func weatherMeta(code: Int, isDay: Bool) -> (label: String, symbol: String) {
        switch code {
        case 0:
            return isDay ? ("Clear & Crisp", "sun.max.fill") : ("Clear Sky", "moon.stars.fill")
        case 1, 2:
            return isDay ? ("Partly Clear", "cloud.sun.fill") : ("Partly Cloudy", "cloud.moon.fill")
        case 3:
            return ("Overcast", "cloud.fill")
        case 45, 48:
            return ("Freezing Fog", "cloud.fog.fill")
        case 51, 53, 55, 56, 57:
            return ("Light Drizzle", "cloud.drizzle.fill")
        case 61, 63, 65, 66, 67:
            return ("Rain", "cloud.rain.fill")
        case 71, 73, 75, 77, 85, 86:
            return ("Snow", "cloud.snow.fill")
        case 80, 81, 82:
            return ("Showers", "cloud.heavyrain.fill")
        case 95, 96, 99:
            return ("Thunderstorm", "cloud.bolt.rain.fill")
        default:
            return isDay ? ("Clear", "sun.max.fill") : ("Clear Night", "moon.stars.fill")
        }
    }

    public static func computeDayPhase(now: Date, sunrise: Date, sunset: Date) -> DayPhase {
        let t = now.timeIntervalSince1970
        let sr = sunrise.timeIntervalSince1970
        let ss = sunset.timeIntervalSince1970
        if t < sr - 2400 { return .night }
        if t < sr + 2700 { return .dawn }
        if t < ss - 4200 { return .day }
        if t < ss + 900 { return .golden }
        if t < ss + 3300 { return .dusk }
        return .night
    }

    /// Deterministic Winter Solstice (Dec 21, 2026) Kansas City, MO fallback so the widget never renders blank.
    public static func winterSolsticeFallback(
        locationName: String = "Kansas City",
        latitude: Double = 39.0997,
        longitude: Double = -94.5786,
        referenceDate: Date = Date()
    ) -> HorizonSnapshot {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Chicago") ?? .current

        let comps = cal.dateComponents([.year, .month, .day], from: referenceDate)
        let year = comps.year ?? 2026
        let month = comps.month ?? 12
        let day = comps.day ?? 21

        let sunrise = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 7, minute: 34)) ?? referenceDate.addingTimeInterval(-28800)
        let sunset = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 16, minute: 59)) ?? referenceDate.addingTimeInterval(5400)

        let totalDay = max(1, sunset.timeIntervalSince(sunrise))
        let elapsed = referenceDate.timeIntervalSince(sunrise)
        let progress = max(0.0, min(1.0, elapsed / totalDay))
        let phase = computeDayPhase(now: referenceDate, sunrise: sunrise, sunset: sunset)

        let remaining = sunset.timeIntervalSince(referenceDate)
        let remainingText: String
        if remaining > 0 && elapsed >= 0 {
            let hrs = Int(remaining) / 3600
            let mins = (Int(remaining) % 3600) / 60
            remainingText = hrs > 0 ? "\(hrs)h \(mins)m left" : "\(mins)m to sunset"
        } else {
            remainingText = "After sunset"
        }

        let temps: [Double] = [31, 34, 37, 38, 36, 33, 29, 27, 25, 24, 23, 22]
        let precips: [Int] = [0, 0, 5, 5, 10, 10, 15, 10, 5, 5, 0, 0]
        let labels = ["12P", "1P", "2P", "3P", "4P", "5P", "6P", "7P", "8P", "9P", "10P", "11P"]
        let hourly = (0..<12).map { idx in
            HourlyForecastPoint(
                date: referenceDate.addingTimeInterval(Double(idx) * 3600),
                hourLabel: labels[idx],
                temperatureF: temps[idx],
                precipProbability: precips[idx],
                weatherCode: idx >= 6 ? 1 : 0
            )
        }

        return HorizonSnapshot(
            locationName: locationName,
            latitude: latitude,
            longitude: longitude,
            fetchedAt: referenceDate,
            isLive: false,
            temperatureF: 34,
            feelsLikeF: 27,
            highF: 38,
            lowF: 22,
            weatherCode: 0,
            conditionLabel: "Clear & Crisp",
            sfSymbol: "sun.max.fill",
            windSpeedMph: 11,
            windDirectionDeg: 315,
            windCardinal: "NW",
            uvIndex: 2.1,
            uvMax: 2.8,
            pressureHpa: 1024,
            pressureTrend: .rising,
            usAqi: 28,
            aqiCategory: "Good",
            sunrise: sunrise,
            sunset: sunset,
            solarProgress: progress == 0 || progress == 1 ? 0.83 : progress,
            dayPhase: phase == .night ? .golden : phase,
            daylightRemainingText: remaining > 0 && elapsed >= 0 ? remainingText : "1h 34m left",
            daylightDurationText: "9h 25m",
            hourly: hourly
        )
    }
}

// MARK: - Open-Meteo Forecast DTOs

struct OpenMeteoForecastResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let apparent_temperature: Double
        let weather_code: Int
        let wind_speed_10m: Double
        let wind_direction_10m: Double
        let pressure_msl: Double
        let uv_index: Double
        let is_day: Int
    }

    struct Hourly: Decodable {
        let time: [String]
        let temperature_2m: [Double]
        let precipitation_probability: [Int?]
        let weather_code: [Int]
        let pressure_msl: [Double]?
    }

    struct Daily: Decodable {
        let temperature_2m_max: [Double]
        let temperature_2m_min: [Double]
        let sunrise: [String]
        let sunset: [String]
        let uv_index_max: [Double]
    }

    let current: Current
    let hourly: Hourly
    let daily: Daily
}

struct OpenMeteoAirQualityResponse: Decodable {
    struct Current: Decodable {
        let us_aqi: Int?
    }
    let current: Current
}

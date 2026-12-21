import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Root Widget View Router

public struct SolsticeHorizonRootView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    public let entry: HorizonEntry

    public init(entry: HorizonEntry) {
        self.entry = entry
    }

    private var palette: HorizonPalette {
        HorizonPalette.forPhase(entry.snapshot.dayPhase)
    }

    public var body: some View {
        Group {
            switch family {
            case .systemSmall:
                SmallHorizonView(entry: entry, palette: palette, renderingMode: renderingMode)
            case .systemMedium:
                MediumHorizonView(entry: entry, palette: palette, renderingMode: renderingMode)
            case .systemLarge:
                LargeHorizonView(entry: entry, palette: palette, renderingMode: renderingMode)
            case .accessoryCircular:
                AccessoryCircularHorizonView(snapshot: entry.snapshot)
            case .accessoryRectangular:
                AccessoryRectangularHorizonView(snapshot: entry.snapshot)
            case .accessoryInline:
                AccessoryInlineHorizonView(snapshot: entry.snapshot)
            default:
                MediumHorizonView(entry: entry, palette: palette, renderingMode: renderingMode)
            }
        }
        .containerBackground(for: .widget) {
            palette.backgroundView(renderingMode: renderingMode)
        }
    }
}

// MARK: - Shared Formatting Helpers

private enum HorizonFormat {
    static func shortTime(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "America/Chicago") ?? .current
        fmt.dateFormat = "h:mm"
        return fmt.string(from: date)
    }

    static func shortTimeMeridiem(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "America/Chicago") ?? .current
        fmt.dateFormat = "h:mma"
        return fmt.string(from: date).lowercased()
    }
}

// MARK: - Interactive Lens Pill Bar

private struct LensSwitcherBar: View {
    let activeLens: TelemetryLens
    let palette: HorizonPalette
    let renderingMode: WidgetRenderingMode
    let compact: Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(TelemetryLens.allCases, id: \.self) { lens in
                let isSelected = lens == activeLens
                Button(intent: SelectTelemetryLensIntent(lens: lens)) {
                    Text(lens.label)
                        .font(.system(size: compact ? 8.5 : 9.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(
                            isSelected
                                ? (renderingMode == .fullColor ? Color(hex: 0x09101F) : Color.primary)
                                : palette.resolvedSecondaryText(renderingMode: renderingMode)
                        )
                        .padding(.horizontal, compact ? 6 : 8)
                        .padding(.vertical, compact ? 3.5 : 4.5)
                        .background {
                            Capsule()
                                .fill(
                                    isSelected
                                        ? (renderingMode == .fullColor ? palette.accent : Color.primary.opacity(0.26))
                                        : (renderingMode == .fullColor ? palette.pillFill : Color.primary.opacity(0.08))
                                )
                        }
                }
                .buttonStyle(.plain)
                .widgetAccentable(isSelected)
            }
        }
    }
}

// MARK: - System Small (162×162)

public struct SmallHorizonView: View {
    let entry: HorizonEntry
    let palette: HorizonPalette
    let renderingMode: WidgetRenderingMode

    private var snap: HorizonSnapshot { entry.snapshot }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top bar: Location + Condition Symbol
            HStack(alignment: .center, spacing: 4) {
                Circle()
                    .fill(snap.isLive ? palette.resolvedAccent(renderingMode: renderingMode) : palette.resolvedTertiaryText(renderingMode: renderingMode))
                    .frame(width: 5, height: 5)
                    .widgetAccentable()

                Text(snap.locationName.uppercased())
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))
                    .lineLimit(1)

                Spacer(minLength: 2)

                Image(systemName: snap.sfSymbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                    .widgetAccentable()
            }

            Spacer(minLength: 4)

            // Oversized editorial temperature
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(Int(snap.temperatureF.rounded()))°")
                    .font(.system(size: 50, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)

                VStack(alignment: .leading, spacing: 1) {
                    Text("H:\(Int(snap.highF.rounded()))°")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))
                    Text("L:\(Int(snap.lowF.rounded()))°")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                }
                .monospacedDigit()
            }

            Text(snap.conditionLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))
                .lineLimit(1)

            Spacer(minLength: 4)

            // Interactive bottom strip: tap cycles lens between Solar Arc & Air/Wind summary
            Button(intent: CycleTelemetryLensIntent()) {
                VStack(spacing: 3) {
                    if entry.activeLens == .airWind {
                        HStack {
                            Label("\(Int(snap.windSpeedMph.rounded())) \(snap.windCardinal)", systemImage: "wind")
                                .font(.system(size: 10, weight: .semibold))
                            Spacer()
                            Text("AQI \(snap.usAqi)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                                .widgetAccentable()
                        }
                        .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .liquidGlassCard(cornerRadius: 10, palette: palette, renderingMode: renderingMode)
                    } else {
                        SolarArcView(
                            progress: snap.solarProgress,
                            palette: palette,
                            renderingMode: renderingMode,
                            compact: true
                        )
                        .frame(height: 24)

                        HStack {
                            Text(snap.dayPhase.label)
                                .font(.system(size: 8.5, weight: .bold))
                                .tracking(0.6)
                                .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                                .widgetAccentable()
                            Spacer()
                            Text(snap.daylightRemainingText)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                                .lineLimit(1)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .padding(14)
    }
}

// MARK: - System Medium (342×162)

public struct MediumHorizonView: View {
    let entry: HorizonEntry
    let palette: HorizonPalette
    let renderingMode: WidgetRenderingMode

    private var snap: HorizonSnapshot { entry.snapshot }

    public var body: some View {
        HStack(spacing: 12) {
            // Left Hero Column
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(snap.isLive ? palette.resolvedAccent(renderingMode: renderingMode) : palette.resolvedTertiaryText(renderingMode: renderingMode))
                        .frame(width: 6, height: 6)
                        .widgetAccentable()

                    Text(snap.locationName.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                HStack(alignment: .top, spacing: 4) {
                    Text("\(Int(snap.temperatureF.rounded()))°")
                        .font(.system(size: 56, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Image(systemName: snap.sfSymbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                        .padding(.top, 8)
                        .widgetAccentable()
                }

                Text(snap.conditionLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text("Feels \(Int(snap.feelsLikeF.rounded()))° · H:\(Int(snap.highF.rounded()))° L:\(Int(snap.lowF.rounded()))°")
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                    .lineLimit(1)
            }
            .frame(width: 132, alignment: .leading)

            // Right Interactive Liquid Glass Telemetry Card
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 4) {
                    LensSwitcherBar(
                        activeLens: entry.activeLens,
                        palette: palette,
                        renderingMode: renderingMode,
                        compact: true
                    )
                    Spacer(minLength: 2)
                    Button(intent: RefreshHorizonIntent()) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(renderingMode == .fullColor ? palette.pillFill : Color.primary.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }

                Group {
                    switch entry.activeLens {
                    case .atmosphere:
                        HourlyTempChartView(
                            points: snap.hourly,
                            palette: palette,
                            renderingMode: renderingMode,
                            showPrecipBars: true
                        )
                    case .solar:
                        VStack(spacing: 6) {
                            SolarArcView(
                                progress: snap.solarProgress,
                                palette: palette,
                                renderingMode: renderingMode,
                                compact: false
                            )
                            .frame(height: 56)

                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("SUNRISE")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                                    Text(HorizonFormat.shortTime(snap.sunrise))
                                        .font(.system(size: 11, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                                }
                                Spacer()
                                VStack(spacing: 1) {
                                    Text(snap.daylightDurationText)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                                        .widgetAccentable()
                                    Text(snap.daylightRemainingText)
                                        .font(.system(size: 8.5, weight: .medium))
                                        .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text("SUNSET")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                                    Text(HorizonFormat.shortTime(snap.sunset))
                                        .font(.system(size: 11, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                                }
                            }
                        }
                    case .airWind:
                        HStack(spacing: 10) {
                            WindCompassView(
                                speedMph: snap.windSpeedMph,
                                directionDeg: snap.windDirectionDeg,
                                cardinal: snap.windCardinal,
                                palette: palette,
                                renderingMode: renderingMode,
                                size: 62
                            )

                            VStack(alignment: .leading, spacing: 5) {
                                MetricRow(
                                    label: "US AQI",
                                    value: "\(snap.usAqi) · \(snap.aqiCategory)",
                                    palette: palette,
                                    renderingMode: renderingMode,
                                    accentValue: true
                                )
                                MetricRow(
                                    label: "UV INDEX",
                                    value: String(format: "%.1f · %@", snap.uvIndex, snap.uvLabel),
                                    palette: palette,
                                    renderingMode: renderingMode
                                )
                                MetricRow(
                                    label: "PRESSURE",
                                    value: "\(Int(snap.pressureHpa.rounded())) hPa \(snap.pressureTrend.symbol)",
                                    palette: palette,
                                    renderingMode: renderingMode
                                )
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: .infinity)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .liquidGlassCard(cornerRadius: 14, palette: palette, renderingMode: renderingMode)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(14)
    }
}

// MARK: - System Large (342×358)

public struct LargeHorizonView: View {
    let entry: HorizonEntry
    let palette: HorizonPalette
    let renderingMode: WidgetRenderingMode

    private var snap: HorizonSnapshot { entry.snapshot }

    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Header: Location, Solstice Badge, Lens Switcher, Refresh
            HStack(spacing: 6) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(snap.isLive ? palette.resolvedAccent(renderingMode: renderingMode) : palette.resolvedTertiaryText(renderingMode: renderingMode))
                        .frame(width: 6, height: 6)
                        .widgetAccentable()
                    Text(snap.locationName.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                LensSwitcherBar(
                    activeLens: entry.activeLens,
                    palette: palette,
                    renderingMode: renderingMode,
                    compact: false
                )

                Button(intent: RefreshHorizonIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(renderingMode == .fullColor ? palette.pillFill : Color.primary.opacity(0.08)))
                }
                .buttonStyle(.plain)
            }

            // Hero Editorial Temperature Row
            HStack(alignment: .center, spacing: 12) {
                Text("\(Int(snap.temperatureF.rounded()))°")
                    .font(.system(size: 64, weight: .ultraLight, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                    .lineLimit(1)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: snap.sfSymbol)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                            .widgetAccentable()
                        Text(snap.conditionLabel)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                    }

                    Text("Feels like \(Int(snap.feelsLikeF.rounded()))° · H:\(Int(snap.highF.rounded()))°  L:\(Int(snap.lowF.rounded()))°")
                        .font(.system(size: 11.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))

                    HStack(spacing: 6) {
                        Text(snap.dayPhase.label)
                            .font(.system(size: 9, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                            .widgetAccentable()
                        Text("·")
                            .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                        Text("Solstice Daylight \(snap.daylightDurationText)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                    }
                }
                Spacer(minLength: 0)
            }

            // Solar Horizon Liquid Glass Card
            VStack(spacing: 6) {
                HStack {
                    Text("SOLAR HORIZON")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                    Spacer()
                    Text(snap.daylightRemainingText)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                        .widgetAccentable()
                }

                SolarArcView(
                    progress: snap.solarProgress,
                    palette: palette,
                    renderingMode: renderingMode,
                    compact: false
                )
                .frame(height: 58)

                HStack {
                    Label(HorizonFormat.shortTimeMeridiem(snap.sunrise), systemImage: "sunrise.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))
                    Spacer()
                    Text("\(Int((snap.solarProgress * 100).rounded()))% of daylight")
                        .font(.system(size: 9.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                    Spacer()
                    Label(HorizonFormat.shortTimeMeridiem(snap.sunset), systemImage: "sunset.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.resolvedSecondaryText(renderingMode: renderingMode))
                }
            }
            .padding(11)
            .liquidGlassCard(cornerRadius: 16, palette: palette, renderingMode: renderingMode)

            // Interactive Bottom Panel (Switches with activeLens)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entry.activeLens.fullTitle.uppercased())
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                    Spacer()
                    Text(snap.isLive ? "OPEN-METEO LIVE" : "WINTER SOLSTICE")
                        .font(.system(size: 8.5, weight: .bold))
                        .tracking(0.7)
                        .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                }

                switch entry.activeLens {
                case .atmosphere, .solar:
                    HourlyTempChartView(
                        points: snap.hourly,
                        palette: palette,
                        renderingMode: renderingMode,
                        showPrecipBars: true
                    )
                    .frame(height: 76)
                case .airWind:
                    HStack(spacing: 14) {
                        WindCompassView(
                            speedMph: snap.windSpeedMph,
                            directionDeg: snap.windDirectionDeg,
                            cardinal: snap.windCardinal,
                            palette: palette,
                            renderingMode: renderingMode,
                            size: 68
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            MetricRow(
                                label: "AIR QUALITY",
                                value: "US AQI \(snap.usAqi) · \(snap.aqiCategory)",
                                palette: palette,
                                renderingMode: renderingMode,
                                accentValue: true
                            )
                            MetricRow(
                                label: "UV INDEX",
                                value: String(format: "%.1f / %.1f max (%@)", snap.uvIndex, snap.uvMax, snap.uvLabel),
                                palette: palette,
                                renderingMode: renderingMode
                            )
                            MetricRow(
                                label: "BAROMETER",
                                value: "\(Int(snap.pressureHpa.rounded())) hPa · \(snap.pressureTrend.label) \(snap.pressureTrend.symbol)",
                                palette: palette,
                                renderingMode: renderingMode
                            )
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(height: 76)
                }
            }
            .padding(11)
            .liquidGlassCard(cornerRadius: 16, palette: palette, renderingMode: renderingMode)

            // Compact 3-Metric Footer Strip
            HStack(spacing: 8) {
                FooterPill(
                    icon: "wind",
                    label: "WIND",
                    value: "\(Int(snap.windSpeedMph.rounded())) mph \(snap.windCardinal)",
                    palette: palette,
                    renderingMode: renderingMode
                )
                FooterPill(
                    icon: "aqi.medium",
                    label: "AQI",
                    value: "\(snap.usAqi) · \(snap.aqiCategory)",
                    palette: palette,
                    renderingMode: renderingMode
                )
                FooterPill(
                    icon: "gauge.with.dots.needle.50percent",
                    label: "BARO",
                    value: "\(Int(snap.pressureHpa.rounded())) \(snap.pressureTrend.symbol)",
                    palette: palette,
                    renderingMode: renderingMode
                )
            }
        }
        .padding(16)
    }
}

// MARK: - Supporting Telemetry Subviews

private struct MetricRow: View {
    let label: String
    let value: String
    let palette: HorizonPalette
    let renderingMode: WidgetRenderingMode
    var accentValue: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 8, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
            Text(value)
                .font(.system(size: 11, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(
                    accentValue
                        ? palette.resolvedAccent(renderingMode: renderingMode)
                        : palette.resolvedPrimaryText(renderingMode: renderingMode)
                )
                .lineLimit(1)
                .widgetAccentable(accentValue)
        }
    }
}

private struct FooterPill: View {
    let icon: String
    let label: String
    let value: String
    let palette: HorizonPalette
    let renderingMode: WidgetRenderingMode

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                .widgetAccentable()
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .font(.system(size: 7.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                Text(value)
                    .font(.system(size: 10, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .liquidGlassCard(cornerRadius: 11, palette: palette, renderingMode: renderingMode)
    }
}

// MARK: - Lock Screen Accessory Views

public struct AccessoryCircularHorizonView: View {
    let snapshot: HorizonSnapshot

    public var body: some View {
        Gauge(value: snapshot.solarProgress, in: 0...1) {
            Image(systemName: snapshot.sfSymbol)
        } currentValueLabel: {
            Text("\(Int(snapshot.temperatureF.rounded()))°")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .gaugeStyle(.accessoryCircular)
        .widgetAccentable()
    }
}

public struct AccessoryRectangularHorizonView: View {
    let snapshot: HorizonSnapshot

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: snapshot.sfSymbol)
                    .widgetAccentable()
                Text("\(Int(snapshot.temperatureF.rounded()))° · \(snapshot.locationName)")
                    .font(.headline)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            Text("\(snapshot.conditionLabel) · AQI \(snapshot.usAqi)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text("Sun \(Int((snapshot.solarProgress * 100).rounded()))% · \(snapshot.daylightRemainingText)")
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

public struct AccessoryInlineHorizonView: View {
    let snapshot: HorizonSnapshot

    public var body: some View {
        Label(
            "\(Int(snapshot.temperatureF.rounded()))° \(snapshot.conditionLabel) · \(snapshot.daylightRemainingText)",
            systemImage: snapshot.sfSymbol
        )
    }
}

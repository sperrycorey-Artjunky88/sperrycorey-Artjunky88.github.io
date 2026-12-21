import SwiftUI
import WidgetKit

// MARK: - Liquid Glass Surface Modifier

public struct LiquidGlassSurface: ViewModifier {
    public let cornerRadius: CGFloat
    public let palette: HorizonPalette
    public let renderingMode: WidgetRenderingMode

    public init(cornerRadius: CGFloat = 14, palette: HorizonPalette, renderingMode: WidgetRenderingMode) {
        self.cornerRadius = cornerRadius
        self.palette = palette
        self.renderingMode = renderingMode
    }

    public func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(renderingMode == .fullColor ? palette.glassFill : Color.primary.opacity(0.08))
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: renderingMode == .fullColor
                                ? [palette.glassBorderTop, palette.glassBorderBottom]
                                : [Color.primary.opacity(0.28), Color.primary.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            }
    }
}

public extension View {
    func liquidGlassCard(
        cornerRadius: CGFloat = 14,
        palette: HorizonPalette,
        renderingMode: WidgetRenderingMode
    ) -> some View {
        modifier(LiquidGlassSurface(cornerRadius: cornerRadius, palette: palette, renderingMode: renderingMode))
    }
}

// MARK: - Solar Horizon Arc Shape & View

public struct SolarArcCurveShape: Shape {
    public let progress: Double // 0.0...1.0
    public let horizonRatio: CGFloat

    public init(progress: Double = 1.0, horizonRatio: CGFloat = 0.78) {
        self.progress = max(0.0, min(1.0, progress))
        self.horizonRatio = horizonRatio
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let steps = 48
        let horizonY = rect.height * horizonRatio
        let amplitude = rect.height * 0.64

        let maxStep = max(1, Int(Double(steps) * progress))
        for i in 0...maxStep {
            let t = Double(i) / Double(steps)
            let x = rect.minX + rect.width * CGFloat(t)
            let y = horizonY - CGFloat(sin(t * .pi)) * amplitude
            if i == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        return path
    }

    public static func sunPoint(in rect: CGRect, progress: Double, horizonRatio: CGFloat = 0.78) -> CGPoint {
        let clamped = max(0.0, min(1.0, progress))
        let horizonY = rect.height * horizonRatio
        let amplitude = rect.height * 0.64
        let x = rect.minX + rect.width * CGFloat(clamped)
        let y = horizonY - CGFloat(sin(clamped * .pi)) * amplitude
        return CGPoint(x: x, y: y)
    }
}

public struct SolarArcView: View {
    public let progress: Double
    public let palette: HorizonPalette
    public let renderingMode: WidgetRenderingMode
    public let compact: Bool

    public init(progress: Double, palette: HorizonPalette, renderingMode: WidgetRenderingMode, compact: Bool = false) {
        self.progress = progress
        self.palette = palette
        self.renderingMode = renderingMode
        self.compact = compact
    }

    public var body: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let horizonY = rect.height * 0.78
            let sunPos = SolarArcCurveShape.sunPoint(in: rect, progress: progress, horizonRatio: 0.78)

            ZStack {
                // Subtle twilight band beneath the horizon
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                renderingMode == .fullColor ? palette.horizonGlow.opacity(0.14) : Color.primary.opacity(0.08),
                                .clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: rect.height - horizonY)
                    .position(x: rect.midX, y: horizonY + (rect.height - horizonY) / 2)

                // Dashed horizon baseline
                Path { p in
                    p.move(to: CGPoint(x: 0, y: horizonY))
                    p.addLine(to: CGPoint(x: rect.width, y: horizonY))
                }
                .stroke(
                    renderingMode == .fullColor ? Color.white.opacity(0.20) : Color.primary.opacity(0.26),
                    style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                )

                // Inactive full solar path track
                SolarArcCurveShape(progress: 1.0)
                    .stroke(
                        renderingMode == .fullColor ? Color.white.opacity(0.16) : Color.primary.opacity(0.22),
                        style: StrokeStyle(lineWidth: compact ? 1.8 : 2.2, lineCap: .round)
                    )

                // Elapsed daylight glowing arc
                SolarArcCurveShape(progress: progress)
                    .stroke(
                        LinearGradient(
                            colors: renderingMode == .fullColor
                                ? [palette.accentSecondary.opacity(0.85), palette.accent]
                                : [Color.primary.opacity(0.55), Color.primary],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: compact ? 2.4 : 2.8, lineCap: .round)
                    )
                    .widgetAccentable()

                // Sun orb outer halo
                Circle()
                    .fill(
                        renderingMode == .fullColor
                            ? palette.accent.opacity(0.32)
                            : Color.primary.opacity(0.25)
                    )
                    .frame(width: compact ? 14 : 18, height: compact ? 14 : 18)
                    .position(sunPos)
                    .widgetAccentable()

                // Sun orb bright core
                Circle()
                    .fill(renderingMode == .fullColor ? Color(hex: 0xFFFBEB) : Color.primary)
                    .frame(width: compact ? 6.5 : 8.5, height: compact ? 6.5 : 8.5)
                    .overlay {
                        Circle()
                            .stroke(
                                renderingMode == .fullColor ? palette.accent : Color.primary,
                                lineWidth: 1.2
                            )
                    }
                    .position(sunPos)
                    .widgetAccentable()
            }
        }
    }
}

// MARK: - Hourly Temperature Spline Shape & Chart

public struct HourlyTempSplineShape: Shape {
    public let values: [Double]
    public let closeArea: Bool

    public init(values: [Double], closeArea: Bool = false) {
        self.values = values
        self.closeArea = closeArea
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        guard values.count >= 2 else { return path }

        let minVal = (values.min() ?? 0) - 2
        let maxVal = (values.max() ?? 100) + 2
        let span = max(1.0, maxVal - minVal)

        let points: [CGPoint] = values.enumerated().map { idx, val in
            let x = rect.minX + rect.width * CGFloat(idx) / CGFloat(values.count - 1)
            let norm = (val - minVal) / span
            let y = rect.maxY - (rect.height * 0.14) - CGFloat(norm) * (rect.height * 0.74)
            return CGPoint(x: x, y: y)
        }

        path.move(to: points[0])
        for i in 1..<points.count {
            let prev = points[i - 1]
            let curr = points[i]
            let midX = (prev.x + curr.x) / 2
            path.addCurve(
                to: curr,
                control1: CGPoint(x: midX, y: prev.y),
                control2: CGPoint(x: midX, y: curr.y)
            )
        }

        if closeArea, let last = points.last, let first = points.first {
            path.addLine(to: CGPoint(x: last.x, y: rect.maxY))
            path.addLine(to: CGPoint(x: first.x, y: rect.maxY))
            path.closeSubpath()
        }

        return path
    }
}

public struct HourlyTempChartView: View {
    public let points: [HourlyForecastPoint]
    public let palette: HorizonPalette
    public let renderingMode: WidgetRenderingMode
    public let showPrecipBars: Bool

    public init(
        points: [HourlyForecastPoint],
        palette: HorizonPalette,
        renderingMode: WidgetRenderingMode,
        showPrecipBars: Bool = true
    ) {
        self.points = Array(points.prefix(8))
        self.palette = palette
        self.renderingMode = renderingMode
        self.showPrecipBars = showPrecipBars
    }

    public var body: some View {
        let temps = points.map(\.temperatureF)
        VStack(spacing: 4) {
            ZStack(alignment: .bottom) {
                // Soft gradient area under spline
                HourlyTempSplineShape(values: temps, closeArea: true)
                    .fill(
                        LinearGradient(
                            colors: renderingMode == .fullColor
                                ? [palette.accent.opacity(0.28), palette.accent.opacity(0.02)]
                                : [Color.primary.opacity(0.20), Color.primary.opacity(0.01)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .widgetAccentable()

                // Precipitation micro-bars along baseline
                if showPrecipBars {
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(points) { pt in
                            let h = max(2, CGFloat(pt.precipProbability) / 100.0 * 18.0)
                            Capsule()
                                .fill(
                                    renderingMode == .fullColor
                                        ? palette.accentSecondary.opacity(pt.precipProbability > 0 ? 0.55 : 0.12)
                                        : Color.primary.opacity(pt.precipProbability > 0 ? 0.35 : 0.10)
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: h)
                        }
                    }
                    .padding(.horizontal, 2)
                }

                // Smooth cubic Bezier curve
                HourlyTempSplineShape(values: temps, closeArea: false)
                    .stroke(
                        LinearGradient(
                            colors: renderingMode == .fullColor
                                ? [palette.accentSecondary, palette.accent]
                                : [Color.primary.opacity(0.7), Color.primary],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                    )
                    .widgetAccentable()
            }

            // Hour & temp ticks
            HStack(spacing: 0) {
                ForEach(Array(points.enumerated()), id: \.element.id) { idx, pt in
                    if idx % 2 == 0 || idx == points.count - 1 {
                        VStack(spacing: 1) {
                            Text("\(Int(pt.temperatureF.rounded()))°")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                            Text(pt.hourLabel)
                                .font(.system(size: 8.5, weight: .medium))
                                .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

// MARK: - Precision Wind Compass View

public struct WindCompassView: View {
    public let speedMph: Double
    public let directionDeg: Double
    public let cardinal: String
    public let palette: HorizonPalette
    public let renderingMode: WidgetRenderingMode
    public let size: CGFloat

    public init(
        speedMph: Double,
        directionDeg: Double,
        cardinal: String,
        palette: HorizonPalette,
        renderingMode: WidgetRenderingMode,
        size: CGFloat = 58
    ) {
        self.speedMph = speedMph
        self.directionDeg = directionDeg
        self.cardinal = cardinal
        self.palette = palette
        self.renderingMode = renderingMode
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(
                    renderingMode == .fullColor ? Color.white.opacity(0.18) : Color.primary.opacity(0.24),
                    lineWidth: 1.5
                )

            // Cardinal ticks
            ForEach(0..<12, id: \.self) { tick in
                Capsule()
                    .fill(
                        tick % 3 == 0
                            ? (renderingMode == .fullColor ? Color.white.opacity(0.45) : Color.primary.opacity(0.55))
                            : (renderingMode == .fullColor ? Color.white.opacity(0.16) : Color.primary.opacity(0.18))
                    )
                    .frame(width: tick % 3 == 0 ? 1.5 : 1, height: tick % 3 == 0 ? 5 : 3)
                    .offset(y: -(size / 2) + 4)
                    .rotationEffect(.degrees(Double(tick) * 30))
            }

            // Directional pointer triangle
            Image(systemName: "arrowtriangle.up.fill")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(palette.resolvedAccent(renderingMode: renderingMode))
                .offset(y: -(size / 2) + 1)
                .rotationEffect(.degrees(directionDeg))
                .widgetAccentable()

            // Center speed readout
            VStack(spacing: -1) {
                Text("\(Int(speedMph.rounded()))")
                    .font(.system(size: size * 0.27, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.resolvedPrimaryText(renderingMode: renderingMode))
                Text(cardinal)
                    .font(.system(size: size * 0.14, weight: .semibold))
                    .foregroundStyle(palette.resolvedTertiaryText(renderingMode: renderingMode))
            }
        }
        .frame(width: size, height: size)
    }
}

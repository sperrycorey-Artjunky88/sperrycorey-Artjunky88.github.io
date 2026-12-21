import SwiftUI
import WidgetKit

// MARK: - Solstice Horizon Widget Definition

public struct SolsticeHorizonWidget: Widget {
    public let kind: String = "SolsticeHorizonWidget"

    public init() {}

    public var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: HorizonConfigIntent.self,
            provider: HorizonTimelineProvider()
        ) { entry in
            SolsticeHorizonRootView(entry: entry)
        }
        .configurationDisplayName("Solstice Horizon")
        .description("Live Open-Meteo atmospheric telemetry, solar horizon arc, hourly temperature spline, and iOS 27 Liquid Glass styling.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
        .contentMarginsDisabled()
    }
}

// MARK: - Widget Bundle Entry Point

@main
public struct SolsticeHorizonWidgetBundle: WidgetBundle {
    public init() {}

    public var body: some Widget {
        SolsticeHorizonWidget()
    }
}

// MARK: - Xcode Previews (Full Color & iOS 27 Tinted / Accented)

#Preview("Small — Full Color", as: .systemSmall) {
    SolsticeHorizonWidget()
} timeline: {
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .atmosphere)
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .airWind)
}

#Preview("Medium — Full Color", as: .systemMedium) {
    SolsticeHorizonWidget()
} timeline: {
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .atmosphere)
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .solar)
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .airWind)
}

#Preview("Large — Full Color", as: .systemLarge) {
    SolsticeHorizonWidget()
} timeline: {
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .atmosphere)
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .airWind)
}

#Preview("Lock Screen — Rectangular", as: .accessoryRectangular) {
    SolsticeHorizonWidget()
} timeline: {
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .solar)
}

#Preview("Medium — iOS 27 Tinted", as: .systemMedium) {
    SolsticeHorizonWidget()
} timeline: {
    HorizonEntry(date: .now, snapshot: .winterSolsticeFallback(), activeLens: .solar)
}

# Solstice Horizon — Core-OS Flagship Widget

**Solstice Horizon** is a standalone atmospheric & solar telemetry widget built for Corey Sperry's **Core-OS AI of the Year Challenge** (Winter Solstice — December 21, 2026).

It ships in **two matching formats** with 1:1 visual and functional parity:
1. **Standalone SwiftUI WidgetKit Package** (`swiftui/`) — Production-grade iOS 17–27 Swift Package with custom `Shape` vector renderers, interactive `AppIntent` controls, dynamic time-of-day sky palettes, and full `@Environment(\.widgetRenderingMode)` iOS 27 Tinted & Liquid Glass adaptation.
2. **Claude iOS Widget** (`claude-widget/`) — Plain ES2022 `widget.js` + `widget.json` (`layout: 2`) ready to run directly on Corey's iPhone 16 Pro Max (iOS 27) with no Mac or Xcode required.

---

## Key Features
- **Live Zero-Key Data Binding**: Fetches real-time atmospheric telemetry and US AQI directly from Open-Meteo (`api.open-meteo.com` & `air-quality-api.open-meteo.com`) for Kansas City, MO (`39.0997, -94.5786`, `America/Chicago`), with a deterministic Winter Solstice fallback so the widget never renders blank offline.
- **Dynamic Time-of-Day Sky Palettes**: Automatically shifts between **Dawn**, **Daylight**, **Golden Hour**, **Twilight**, and **Night** palettes based on live sunrise/sunset windows.
- **Custom Vector Telemetry**:
  - **Solar Horizon Arc**: Dashed horizon baseline, full daylight path, glowing elapsed daylight progress curve, and luminous sun orb.
  - **Hourly Temperature Spline**: Smooth cubic Bézier curve with gradient fill, hourly ticks, and precipitation micro-bars (SwiftUI).
  - **Air & Wind Suite**: Wind speed/direction compass, US AQI circular gauge, UV Index, and barometric pressure trend (`↗` / `→` / `↘`).
- **Interactive On-Widget Controls**:
  - **Telemetry Lens Switcher**: Tap `ATMOS`, `SOLAR`, or `AIR` directly on the Home Screen (or tap the footer on Small) to switch telemetry lenses without opening an app.
  - **Manual Refresh**: One-tap immediate refresh button.
- **iOS 27 Tinted & Liquid Glass Compatibility**:
  - Uses `.widgetAccentable()`, `.containerBackground(for: .widget)`, and `@Environment(\.widgetRenderingMode)` in SwiftUI, plus `accentable: true`, `tint`, and `containerBackground` in the Claude Widget so frosted monochrome Tinted mode stays razor-sharp.
- **All Widget Families**: Home Screen Small (`162×162`), Medium (`342×162`), Large (`342×358`), plus Lock Screen Circular, Rectangular, and Inline accessories.

---

## Repository Layout
```text
CoreOS-SolsticeHorizon/
├── README.md
├── swiftui/
│   ├── Package.swift
│   └── Sources/SolsticeHorizonWidget/
│       ├── HorizonModels.swift          # TelemetryLens, DayPhase, PressureTrend, HorizonSnapshot, Winter Solstice fallback
│       ├── HorizonDataStore.swift       # Actor-isolated Open-Meteo fetcher, App Group cache, AppIntents, TimelineProvider
│       ├── HorizonTheme.swift           # Dynamic 5-phase sky palettes + iOS 27 Liquid Glass & Tinted rendering adaptation
│       ├── HorizonShapes.swift          # SolarArcCurveShape, HourlyTempSplineShape, WindCompassView, LiquidGlassSurface
│       ├── HorizonViews.swift           # Small, Medium, Large, and Lock Screen accessory views + interactive lens pills
│       └── SolsticeHorizonWidget.swift  # Widget, @main WidgetBundle, and #Preview blocks
├── claude-widget/
│   ├── widget.js                        # Plain ES2022 Claude iOS Widget (layout: 2)
│   └── widget.json                      # Validated Claude Widget manifest
└── previews/
    ├── solstice-horizon-fullcolor.png   # 2× Retina Full-Color Liquid Glass showcase
    ├── solstice-horizon-tinted.png      # 2× Retina iOS 27 Tinted / Liquid Glass showcase
    └── render-showcase.mjs              # Reproducible 2× Retina node-tree preview renderer
```

---

## Using on iPhone 16 Pro Max (No Mac Needed — Claude iOS Widget)
1. Open the **Claude app** on iOS 27 (Home Screen → Edit → Add Widget → Claude → Widgets, or import `claude-widget/widget.js` + `claude-widget/widget.json` via the Claude widget workflow).
2. Or paste the `prompt` from `claude-widget/widget.json` directly into Claude on iOS to generate the native widget on-device.
3. Tap **ATMOS / SOLAR / AIR** or the refresh icon directly on your Home Screen.

## Building in Xcode (SwiftUI WidgetKit Package)
1. Add `swiftui/` as a local Swift Package or drag `Sources/SolsticeHorizonWidget/` into a Widget Extension target (iOS 17+, Swift 5.10+).
2. Enable an App Group (`group.com.coreos.solsticehorizon`) if sharing state with a host app; otherwise the store gracefully falls back to `UserDefaults.standard`.
3. Preview all families and Tinted mode directly via the included `#Preview` macros in `SolsticeHorizonWidget.swift`.

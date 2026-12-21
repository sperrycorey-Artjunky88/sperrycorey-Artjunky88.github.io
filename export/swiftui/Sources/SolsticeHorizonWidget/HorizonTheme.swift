import SwiftUI
import WidgetKit

// MARK: - Dynamic Sky & Liquid Glass Theme

public struct HorizonPalette: Sendable {
    public let phase: DayPhase
    public let skyTop: Color
    public let skyMid: Color
    public let skyBottom: Color
    public let horizonGlow: Color
    public let accent: Color
    public let accentSecondary: Color
    public let primaryText: Color
    public let secondaryText: Color
    public let tertiaryText: Color
    public let glassFill: Color
    public let glassBorderTop: Color
    public let glassBorderBottom: Color
    public let pillFill: Color

    public init(
        phase: DayPhase,
        skyTop: Color,
        skyMid: Color,
        skyBottom: Color,
        horizonGlow: Color,
        accent: Color,
        accentSecondary: Color,
        primaryText: Color,
        secondaryText: Color,
        tertiaryText: Color,
        glassFill: Color,
        glassBorderTop: Color,
        glassBorderBottom: Color,
        pillFill: Color
    ) {
        self.phase = phase
        self.skyTop = skyTop
        self.skyMid = skyMid
        self.skyBottom = skyBottom
        self.horizonGlow = horizonGlow
        self.accent = accent
        self.accentSecondary = accentSecondary
        self.primaryText = primaryText
        self.secondaryText = secondaryText
        self.tertiaryText = tertiaryText
        self.glassFill = glassFill
        self.glassBorderTop = glassBorderTop
        self.glassBorderBottom = glassBorderBottom
        self.pillFill = pillFill
    }

    public static func forPhase(_ phase: DayPhase) -> HorizonPalette {
        switch phase {
        case .dawn:
            return HorizonPalette(
                phase: .dawn,
                skyTop: Color(hex: 0x0B1026),
                skyMid: Color(hex: 0x1E264A),
                skyBottom: Color(hex: 0x4D3248),
                horizonGlow: Color(hex: 0xF59E6C),
                accent: Color(hex: 0xFFB07C),
                accentSecondary: Color(hex: 0x7DD3FC),
                primaryText: Color(hex: 0xF8FAFC),
                secondaryText: Color(hex: 0xCBD5E1),
                tertiaryText: Color(hex: 0x94A3B8),
                glassFill: Color.white.opacity(0.08),
                glassBorderTop: Color.white.opacity(0.28),
                glassBorderBottom: Color.white.opacity(0.06),
                pillFill: Color.white.opacity(0.11)
            )
        case .day:
            return HorizonPalette(
                phase: .day,
                skyTop: Color(hex: 0x091428),
                skyMid: Color(hex: 0x102544),
                skyBottom: Color(hex: 0x1A395E),
                horizonGlow: Color(hex: 0x38BDF8),
                accent: Color(hex: 0x38BDF8),
                accentSecondary: Color(hex: 0xFBBF24),
                primaryText: Color(hex: 0xF8FAFC),
                secondaryText: Color(hex: 0xCBD5E1),
                tertiaryText: Color(hex: 0x8BA3C0),
                glassFill: Color.white.opacity(0.075),
                glassBorderTop: Color.white.opacity(0.26),
                glassBorderBottom: Color.white.opacity(0.05),
                pillFill: Color.white.opacity(0.10)
            )
        case .golden:
            return HorizonPalette(
                phase: .golden,
                skyTop: Color(hex: 0x0D1326),
                skyMid: Color(hex: 0x1D2240),
                skyBottom: Color(hex: 0x3E283C),
                horizonGlow: Color(hex: 0xF59E0B),
                accent: Color(hex: 0xFBBF24),
                accentSecondary: Color(hex: 0x38BDF8),
                primaryText: Color(hex: 0xFAF7F2),
                secondaryText: Color(hex: 0xD6CECA),
                tertiaryText: Color(hex: 0xA69BA4),
                glassFill: Color.white.opacity(0.08),
                glassBorderTop: Color(hex: 0xFDE68A).opacity(0.30),
                glassBorderBottom: Color.white.opacity(0.05),
                pillFill: Color.white.opacity(0.11)
            )
        case .dusk:
            return HorizonPalette(
                phase: .dusk,
                skyTop: Color(hex: 0x070B1A),
                skyMid: Color(hex: 0x141B38),
                skyBottom: Color(hex: 0x2B2145),
                horizonGlow: Color(hex: 0xA78BFA),
                accent: Color(hex: 0xC4B5FD),
                accentSecondary: Color(hex: 0x38BDF8),
                primaryText: Color(hex: 0xF5F3FF),
                secondaryText: Color(hex: 0xC7D2FE),
                tertiaryText: Color(hex: 0x8E97BA),
                glassFill: Color.white.opacity(0.075),
                glassBorderTop: Color.white.opacity(0.24),
                glassBorderBottom: Color.white.opacity(0.05),
                pillFill: Color.white.opacity(0.10)
            )
        case .night:
            return HorizonPalette(
                phase: .night,
                skyTop: Color(hex: 0x05070F),
                skyMid: Color(hex: 0x0B1021),
                skyBottom: Color(hex: 0x121A33),
                horizonGlow: Color(hex: 0x60A5FA),
                accent: Color(hex: 0x7DD3FC),
                accentSecondary: Color(hex: 0xA78BFA),
                primaryText: Color(hex: 0xF8FAFC),
                secondaryText: Color(hex: 0xBCC7DC),
                tertiaryText: Color(hex: 0x7C8BA6),
                glassFill: Color.white.opacity(0.065),
                glassBorderTop: Color.white.opacity(0.22),
                glassBorderBottom: Color.white.opacity(0.04),
                pillFill: Color.white.opacity(0.09)
            )
        }
    }

    public func backgroundView(renderingMode: WidgetRenderingMode) -> some View {
        ZStack {
            if renderingMode == .fullColor {
                LinearGradient(
                    colors: [skyTop, skyMid, skyBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Soft atmospheric horizon luminance
                RadialGradient(
                    colors: [horizonGlow.opacity(0.24), horizonGlow.opacity(0.06), .clear],
                    center: UnitPoint(x: 0.78, y: 0.88),
                    startRadius: 8,
                    endRadius: 210
                )

                // Specular top-left Liquid Glass sheen
                LinearGradient(
                    colors: [Color.white.opacity(0.08), Color.clear, Color.black.opacity(0.18)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                // iOS 27 Tinted / Liquid Glass mode: yield to system frosted glass backdrop
                Color.clear
            }
        }
    }

    public func resolvedAccent(renderingMode: WidgetRenderingMode) -> Color {
        renderingMode == .fullColor ? accent : .primary
    }

    public func resolvedPrimaryText(renderingMode: WidgetRenderingMode) -> Color {
        renderingMode == .fullColor ? primaryText : .primary
    }

    public func resolvedSecondaryText(renderingMode: WidgetRenderingMode) -> Color {
        renderingMode == .fullColor ? secondaryText : .primary.opacity(0.72)
    }

    public func resolvedTertiaryText(renderingMode: WidgetRenderingMode) -> Color {
        renderingMode == .fullColor ? tertiaryText : .primary.opacity(0.52)
    }
}

// MARK: - Color Hex Helper

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

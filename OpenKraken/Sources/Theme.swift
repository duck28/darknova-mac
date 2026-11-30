import SwiftUI

public struct KrakenTheme: Sendable {
    public let bgApp: Color
    public let bgChrome: Color
    public let bgToolbar: Color
    public let bgSidebar: Color
    public let bgCanvas: Color
    public let bgInspector: Color
    public let bgElevated: Color
    public let bgHover: Color
    public let bgActive: Color
    public let bgInput: Color
    public let bgModal: Color

    public let borderSubtle: Color
    public let borderDefault: Color

    public let textPrimary: Color
    public let textSecondary: Color
    public let textMuted: Color

    public let accentTeal: Color
    public let accentGreen: Color
    public let accentRed: Color
    public let accentAmber: Color
    public let accentBlue: Color
    public let accentPurple: Color

    public static func forName(_ name: ThemeName) -> KrakenTheme {
        switch name {
        case .dark:
            return KrakenTheme(
                bgApp: Color(hex: "#161a21"),
                bgChrome: Color(hex: "#222731"),
                bgToolbar: Color(hex: "#1e232c"),
                bgSidebar: Color(hex: "#161a21"),
                bgCanvas: Color(hex: "#1b1f27"),
                bgInspector: Color(hex: "#181c24"),
                bgElevated: Color(hex: "#2a303c"),
                bgHover: Color(hex: "#2f3644"),
                bgActive: Color(hex: "#343d4d"),
                bgInput: Color(hex: "#14181f"),
                bgModal: Color(hex: "#1e232c"),
                borderSubtle: Color(hex: "#282e39"),
                borderDefault: Color(hex: "#323946"),
                textPrimary: Color(hex: "#e2e8f0"),
                textSecondary: Color(hex: "#8b949e"),
                textMuted: Color(hex: "#636d7a"),
                accentTeal: Color(hex: "#1fb59b"),
                accentGreen: Color(hex: "#3fb950"),
                accentRed: Color(hex: "#f85149"),
                accentAmber: Color(hex: "#d29922"),
                accentBlue: Color(hex: "#58a6ff"),
                accentPurple: Color(hex: "#a87ffb")
            )
        case .midnight:
            return KrakenTheme(
                bgApp: Color(hex: "#0f1320"),
                bgChrome: Color(hex: "#161b2e"),
                bgToolbar: Color(hex: "#131829"),
                bgSidebar: Color(hex: "#0f1320"),
                bgCanvas: Color(hex: "#111626"),
                bgInspector: Color(hex: "#101524"),
                bgElevated: Color(hex: "#1d243b"),
                bgHover: Color(hex: "#252e4a"),
                bgActive: Color(hex: "#2e3959"),
                bgInput: Color(hex: "#0b0f1a"),
                bgModal: Color(hex: "#151b2e"),
                borderSubtle: Color(hex: "#1f2740"),
                borderDefault: Color(hex: "#293352"),
                textPrimary: Color(hex: "#e6ecff"),
                textSecondary: Color(hex: "#8c99bf"),
                textMuted: Color(hex: "#5c678a"),
                accentTeal: Color(hex: "#26c6da"),
                accentGreen: Color(hex: "#4cd964"),
                accentRed: Color(hex: "#ff6b6b"),
                accentAmber: Color(hex: "#feca57"),
                accentBlue: Color(hex: "#54a0ff"),
                accentPurple: Color(hex: "#a87ffb")
            )
        case .light:
            return KrakenTheme(
                bgApp: Color(hex: "#f3f5f8"),
                bgChrome: Color(hex: "#e5e9f0"),
                bgToolbar: Color(hex: "#eef1f6"),
                bgSidebar: Color(hex: "#f5f7fa"),
                bgCanvas: Color(hex: "#ffffff"),
                bgInspector: Color(hex: "#f8fafc"),
                bgElevated: Color(hex: "#ffffff"),
                bgHover: Color(hex: "#e7ebf2"),
                bgActive: Color(hex: "#dce3ee"),
                bgInput: Color(hex: "#ffffff"),
                bgModal: Color(hex: "#ffffff"),
                borderSubtle: Color(hex: "#e2e8f0"),
                borderDefault: Color(hex: "#cbd5e1"),
                textPrimary: Color(hex: "#1e293b"),
                textSecondary: Color(hex: "#475569"),
                textMuted: Color(hex: "#64748b"),
                accentTeal: Color(hex: "#0d9488"),
                accentGreen: Color(hex: "#16a34a"),
                accentRed: Color(hex: "#dc2626"),
                accentAmber: Color(hex: "#d97706"),
                accentBlue: Color(hex: "#2563eb"),
                accentPurple: Color(hex: "#7c3aed")
            )
        case .highContrast:
            return KrakenTheme(
                bgApp: Color(hex: "#000000"),
                bgChrome: Color(hex: "#0a0c10"),
                bgToolbar: Color(hex: "#0e1117"),
                bgSidebar: Color(hex: "#050608"),
                bgCanvas: Color(hex: "#000000"),
                bgInspector: Color(hex: "#050608"),
                bgElevated: Color(hex: "#161b22"),
                bgHover: Color(hex: "#21262d"),
                bgActive: Color(hex: "#30363d"),
                bgInput: Color(hex: "#000000"),
                bgModal: Color(hex: "#0d1117"),
                borderSubtle: Color(hex: "#30363d"),
                borderDefault: Color(hex: "#484f58"),
                textPrimary: Color(hex: "#ffffff"),
                textSecondary: Color(hex: "#c9d1d9"),
                textMuted: Color(hex: "#8b949e"),
                accentTeal: Color(hex: "#2ee6c5"),
                accentGreen: Color(hex: "#4ae168"),
                accentRed: Color(hex: "#ff6a69"),
                accentAmber: Color(hex: "#ffbe3b"),
                accentBlue: Color(hex: "#79c0ff"),
                accentPurple: Color(hex: "#c5a3ff")
            )
        }
    }
}

public extension Color {
    init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch clean.count {
        case 6:
            (r, g, b, a) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF, 255)
        case 8:
            (r, g, b, a) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b, a) = (31, 181, 155, 255)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: Double(a) / 255)
    }
}

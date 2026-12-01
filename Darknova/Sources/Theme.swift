import SwiftUI

/// Darknova design tokens: monochrome first, colour only where it carries data.
/// One definition with two palettes; `ThemeName.system` picks one from the macOS appearance.
public struct AppTheme: Sendable {
    public let isDark: Bool

    // Surfaces
    /// Window background.
    public let bg: Color
    /// Sidebars, inspector, popovers, modals.
    public let panel: Color
    /// Hover rows, inputs, selected-but-unfocused.
    public let raised: Color
    /// 1px hairline separators.
    public let line: Color
    /// Input borders, ghost button borders, focused separators.
    public let lineStrong: Color

    // Text
    /// Primary text, primary button fill, selection fill.
    public let fg: Color
    /// Secondary text.
    public let soft: Color
    /// Labels, placeholders, timestamps.
    public let muted: Color
    /// Selected row background (fg at low alpha).
    public let selection: Color

    // Data colours
    public let added: Color
    public let addedBg: Color
    public let removed: Color
    public let removedBg: Color
    public let danger: Color
    public let warning: Color
    public let success: Color
    /// Commit graph lane 0 (the main line).
    public let laneMain: Color

    /// Text drawn on an fg-filled surface (primary buttons, HEAD pill, active segment).
    public var onFg: Color { bg }
    /// Modal backdrop.
    public var backdrop: Color { Color.black.opacity(0.6) }
    public var colorScheme: ColorScheme { isDark ? .dark : .light }

    public static let dark = AppTheme(
        isDark: true,
        bg: Color(hex: "#000000"),
        panel: Color(hex: "#0a0a0a"),
        raised: Color(hex: "#141414"),
        line: Color(hex: "#1c1c1c"),
        lineStrong: Color(hex: "#2e2e2e"),
        fg: Color(hex: "#ffffff"),
        soft: Color(hex: "#a5a5a5"),
        muted: Color(hex: "#808080"),
        selection: Color.white.opacity(0.10),
        added: Color(hex: "#3fb950"),
        addedBg: Color(hex: "#3fb950").opacity(0.10),
        removed: Color(hex: "#f85149"),
        removedBg: Color(hex: "#f85149").opacity(0.10),
        danger: Color(hex: "#f85149"),
        warning: Color(hex: "#d29922"),
        success: Color(hex: "#3fb950"),
        laneMain: Color(hex: "#e6e6e6")
    )

    public static let light = AppTheme(
        isDark: false,
        bg: Color(hex: "#fafafa"),
        panel: Color(hex: "#ffffff"),
        raised: Color(hex: "#f0f0f0"),
        line: Color(hex: "#e3e3e3"),
        lineStrong: Color(hex: "#c4c4c4"),
        fg: Color(hex: "#0d0d0d"),
        soft: Color(hex: "#4d4d4d"),
        muted: Color(hex: "#6b6b6b"),
        selection: Color.black.opacity(0.07),
        added: Color(hex: "#1a7f37"),
        addedBg: Color(hex: "#3fb950").opacity(0.10),
        removed: Color(hex: "#cf222e"),
        removedBg: Color(hex: "#f85149").opacity(0.10),
        danger: Color(hex: "#f85149"),
        warning: Color(hex: "#d29922"),
        success: Color(hex: "#3fb950"),
        laneMain: Color(hex: "#1a1a1a")
    )

    public static func resolve(_ name: ThemeName, systemIsDark: Bool) -> AppTheme {
        switch name {
        case .dark: return AppTheme.dark
        case .light: return AppTheme.light
        case .system: return systemIsDark ? AppTheme.dark : AppTheme.light
        }
    }

    /// Colour for a graph lane hex from `graphPaletteHex`; lane 0 follows the foreground.
    public func laneColor(_ hex: String) -> Color {
        if let main = graphPaletteHex.first, hex.lowercased() == main.lowercased() {
            return laneMain
        }
        return Color(hex: hex)
    }
}

/// Type scale. System fonts (SF Pro / SF Mono) stand in for Inter, Space Grotesk and
/// JetBrains Mono so both build paths (swiftc script and XcodeGen) need no bundled fonts.
public enum AppFont {
    /// Body text, 13pt (12pt in dense lists).
    public static func body(_ size: CGFloat = 13, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// SHAs, paths, diffs, terminal, numbers.
    public static func mono(_ size: CGFloat = 12, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// Headings in sheets and on the start page.
    public static func heading(_ size: CGFloat = 16) -> Font {
        .system(size: size, weight: .bold)
    }

    /// Uppercase tracked labels, section and column headers.
    public static let label: Font = .system(size: 10.5, weight: .semibold)
    /// Letter spacing for uppercase labels (about 0.2em at 10.5pt).
    public static let labelTracking: CGFloat = 2.0
    /// Letter spacing for buttons and segments (about 0.14em at 11pt).
    public static let buttonTracking: CGFloat = 1.4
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
            (r, g, b, a) = (128, 128, 128, 255)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: Double(a) / 255)
    }
}

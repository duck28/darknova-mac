import SwiftUI

// Darknova design kit: square corners everywhere, hairlines instead of boxes,
// uppercase tracked labels, monochrome controls. Shared by every view.

// MARK: - Theme in the environment

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue: AppTheme = AppTheme.dark
}

extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}

extension View {
    /// Applies the theme and the square control styles to a window or sheet root.
    func appChrome(_ theme: AppTheme) -> some View {
        self
            .environment(\.appTheme, theme)
            .buttonStyle(AppButtonStyle())
            .toggleStyle(AppCheckboxStyle())
            .tint(theme.fg)
            .foregroundStyle(theme.fg)
            .preferredColorScheme(theme.colorScheme)
    }

    /// Square input: raised fill, 1px line-strong border.
    func appField() -> some View {
        modifier(AppFieldModifier())
    }

    /// Square multi-line editor surface.
    func appEditor() -> some View {
        modifier(AppEditorModifier())
    }

    /// Square menu button frame (applied to a `Menu`, not to its label).
    func appMenuFrame(height: CGFloat = 26) -> some View {
        modifier(AppMenuFrameModifier(height: height))
    }
}

// MARK: - Buttons

enum AppButtonKind {
    /// fg fill, bg text; hover inverts.
    case primary
    /// Transparent, 1px line-strong border; hover border fg.
    case ghost
    /// Transparent, danger text and border.
    case danger
    /// Borderless caption-style action (e.g. "Stage all", "Clear").
    case text
}

struct AppButtonStyle: ButtonStyle {
    var kind: AppButtonKind = .ghost

    init(_ kind: AppButtonKind = .ghost) {
        self.kind = kind
    }

    func makeBody(configuration: Configuration) -> some View {
        AppButtonBody(content: configuration.label, isPressed: configuration.isPressed, kind: kind)
    }
}

private struct AppButtonBody<Content: View>: View {
    let content: Content
    let isPressed: Bool
    let kind: AppButtonKind

    @Environment(\.appTheme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    @State private var hovering = false

    var body: some View {
        let small: Bool = controlSize == .small || controlSize == .mini
        let isText: Bool = kind == .text
        let fontSize: CGFloat = isText ? 10.5 : (small ? 10.5 : 11)
        let hPad: CGFloat = isText ? 0 : (small ? 8 : 12)
        let minH: CGFloat = isText ? 16 : (small ? 22 : 28)
        let alpha: Double = isEnabled ? (isPressed ? 0.75 : 1.0) : 0.4

        content
            .font(.system(size: fontSize, weight: .semibold))
            .textCase(.uppercase)
            .tracking(AppFont.buttonTracking)
            .lineLimit(1)
            .padding(.horizontal, hPad)
            .frame(minHeight: minH)
            .foregroundStyle(textColor)
            .background(fillColor)
            .overlay {
                if !isText {
                    Rectangle().strokeBorder(borderColor, lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
            .opacity(alpha)
            .onHover { inside in hovering = inside }
            .animation(.easeOut(duration: 0.12), value: hovering)
    }

    private var hot: Bool { hovering && isEnabled }

    private var textColor: Color {
        switch kind {
        case .primary: return hot ? t.fg : t.onFg
        case .ghost: return t.fg
        case .danger: return t.danger
        case .text: return hot ? t.fg : t.soft
        }
    }

    private var fillColor: Color {
        switch kind {
        case .primary: return hot ? t.bg : t.fg
        case .ghost: return Color.clear
        case .danger: return hot ? t.danger.opacity(0.12) : Color.clear
        case .text: return Color.clear
        }
    }

    private var borderColor: Color {
        switch kind {
        case .primary: return t.fg
        case .ghost: return hot ? t.fg : t.lineStrong
        case .danger: return t.danger
        case .text: return Color.clear
        }
    }
}

/// Icon-only button: no background until hover, square hit area.
struct AppIconButtonStyle: ButtonStyle {
    var active: Bool = false
    var size: CGFloat = 26
    var tint: Color? = nil

    init(active: Bool = false, size: CGFloat = 26, tint: Color? = nil) {
        self.active = active
        self.size = size
        self.tint = tint
    }

    func makeBody(configuration: Configuration) -> some View {
        AppIconButtonBody(content: configuration.label, isPressed: configuration.isPressed, active: active, size: size, tint: tint)
    }
}

private struct AppIconButtonBody<Content: View>: View {
    let content: Content
    let isPressed: Bool
    let active: Bool
    let size: CGFloat
    let tint: Color?

    @Environment(\.appTheme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        let hot: Bool = hovering && isEnabled
        let fill: Color = (hot || active) ? t.raised : Color.clear
        let color: Color = tint ?? ((hot || active) ? t.fg : t.soft)
        let alpha: Double = isEnabled ? (isPressed ? 0.7 : 1.0) : 0.35

        content
            .font(.system(size: 12, weight: .regular))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(fill)
            .overlay(alignment: .bottom) {
                if active {
                    Rectangle().fill(t.fg).frame(height: 2)
                }
            }
            .contentShape(Rectangle())
            .opacity(alpha)
            .onHover { inside in hovering = inside }
    }
}

/// Toolbar action: icon plus optional caption, no border; hover raised,
/// active state raised with a 2px fg bar along the bottom edge.
struct AppToolbarButtonStyle: ButtonStyle {
    var active: Bool = false

    init(active: Bool = false) {
        self.active = active
    }

    func makeBody(configuration: Configuration) -> some View {
        AppToolbarButtonBody(content: configuration.label, isPressed: configuration.isPressed, active: active)
    }
}

private struct AppToolbarButtonBody<Content: View>: View {
    let content: Content
    let isPressed: Bool
    let active: Bool

    @Environment(\.appTheme) private var t
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        let hot: Bool = hovering && isEnabled
        let fill: Color = (hot || active) ? t.raised : Color.clear
        let color: Color = (hot || active) ? t.fg : t.soft
        let alpha: Double = isEnabled ? (isPressed ? 0.7 : 1.0) : 0.35

        content
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .frame(minWidth: 28)
            .frame(height: 28)
            .background(fill)
            .overlay(alignment: .bottom) {
                if active {
                    Rectangle().fill(t.fg).frame(height: 2)
                }
            }
            .contentShape(Rectangle())
            .opacity(alpha)
            .onHover { inside in hovering = inside }
    }
}

/// Full-width list row button: hover raised, no uppercase.
struct AppRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        AppRowButtonBody(content: configuration.label, isPressed: configuration.isPressed)
    }
}

private struct AppRowButtonBody<Content: View>: View {
    let content: Content
    let isPressed: Bool

    @Environment(\.appTheme) private var t
    @State private var hovering = false

    var body: some View {
        let fill: Color = isPressed ? t.selection : (hovering ? t.raised : Color.clear)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill)
            .contentShape(Rectangle())
            .onHover { inside in hovering = inside }
    }
}

// MARK: - Toggles

/// Square check box.
struct AppCheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        AppCheckboxBody(configuration: configuration)
    }
}

private struct AppCheckboxBody: View {
    let configuration: ToggleStyleConfiguration

    @Environment(\.appTheme) private var t
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let on: Bool = configuration.isOn
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 7) {
                ZStack {
                    Rectangle().fill(on ? t.fg : Color.clear)
                    Rectangle().strokeBorder(on ? t.fg : t.lineStrong, lineWidth: 1)
                    if on {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(t.onFg)
                    }
                }
                .frame(width: 13, height: 13)
                configuration.label
                    .foregroundStyle(t.fg)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1.0 : 0.4)
    }
}

// MARK: - Segmented control and menu picker

/// Square segments separated by hairlines; the active segment is inverted.
struct AppSegmented<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(Value, String)]

    @Environment(\.appTheme) private var t

    init(selection: Binding<Value>, options: [(Value, String)]) {
        self._selection = selection
        self.options = options
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { idx, option in
                let active: Bool = option.0 == selection
                Button {
                    selection = option.0
                } label: {
                    Text(option.1)
                        .font(.system(size: 10.5, weight: .semibold))
                        .textCase(.uppercase)
                        .tracking(AppFont.buttonTracking)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity)
                        .frame(height: 24)
                        .foregroundStyle(active ? t.onFg : t.soft)
                        .background(active ? t.fg : Color.clear)
                        .overlay(alignment: .leading) {
                            if idx > 0 {
                                Rectangle().fill(t.lineStrong).frame(width: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .overlay {
            Rectangle().strokeBorder(t.lineStrong, lineWidth: 1)
        }
    }
}

/// Square drop-down picker built on `Menu` (system pop-up buttons are rounded).
struct AppMenuPicker<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(Value, String)]
    let width: CGFloat?

    @Environment(\.appTheme) private var t

    init(selection: Binding<Value>, options: [(Value, String)], width: CGFloat? = nil) {
        self._selection = selection
        self.options = options
        self.width = width
    }

    var body: some View {
        let current: String = options.first(where: { $0.0 == selection })?.1 ?? ""
        Menu {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                Button(option.1) { selection = option.0 }
            }
        } label: {
            Text(current)
                .font(.system(size: 12))
                .lineLimit(1)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.visible)
        .frame(width: width)
        .appMenuFrame()
    }
}

// MARK: - Inputs

private struct AppFieldModifier: ViewModifier {
    @Environment(\.appTheme) private var t
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.system(size: 12))
            .focused($focused)
            .padding(.horizontal, 8)
            .frame(minHeight: 26)
            .background(t.raised)
            .overlay {
                Rectangle().strokeBorder(focused ? t.fg : t.lineStrong, lineWidth: 1)
            }
    }
}

private struct AppEditorModifier: ViewModifier {
    @Environment(\.appTheme) private var t

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .padding(6)
            .background(t.raised)
            .overlay {
                Rectangle().strokeBorder(t.lineStrong, lineWidth: 1)
            }
    }
}

private struct AppMenuFrameModifier: ViewModifier {
    let height: CGFloat
    @Environment(\.appTheme) private var t

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 8)
            .frame(height: height)
            .background(t.raised)
            .overlay {
                Rectangle().strokeBorder(t.lineStrong, lineWidth: 1)
            }
    }
}

// MARK: - Labels, hairlines, pills, dots

/// Uppercase tracked label (section headers, column headers, captions).
struct AppLabel: View {
    let text: String
    let color: Color?

    @Environment(\.appTheme) private var t

    init(_ text: String, color: Color? = nil) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .font(AppFont.label)
            .textCase(.uppercase)
            .tracking(AppFont.labelTracking)
            .foregroundStyle(color ?? t.muted)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}

/// 1px separator in the `line` colour (or `lineStrong`).
struct AppHairline: View {
    let vertical: Bool
    let strong: Bool

    @Environment(\.appTheme) private var t

    init(vertical: Bool = false, strong: Bool = false) {
        self.vertical = vertical
        self.strong = strong
    }

    var body: some View {
        let color: Color = strong ? t.lineStrong : t.line
        if vertical {
            Rectangle().fill(color).frame(width: 1)
        } else {
            Rectangle().fill(color).frame(height: 1)
        }
    }
}

/// Section header: top hairline plus an uppercase label and an optional trailing view.
struct AppSectionHeader<Trailing: View>: View {
    let title: String
    let trailing: Trailing

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppHairline()
            HStack(spacing: 8) {
                AppLabel(title)
                    .layoutPriority(-1)
                Spacer(minLength: 4)
                trailing
            }
        }
    }
}

extension AppSectionHeader where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}

/// Square ref pill: 1px border in the lane colour, mono 11pt; filled only for HEAD.
struct AppPill: View {
    let text: String
    let color: Color
    let filled: Bool
    let icon: String?
    let maxWidth: CGFloat?

    @Environment(\.appTheme) private var t

    init(_ text: String, color: Color, filled: Bool = false, icon: String? = nil, maxWidth: CGFloat? = nil) {
        self.text = text
        self.color = color
        self.filled = filled
        self.icon = icon
        self.maxWidth = maxWidth
    }

    var body: some View {
        HStack(spacing: 3) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 8.5, weight: .regular))
            }
            Text(text)
                .font(AppFont.mono(11))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(maxWidth: maxWidth, alignment: .leading)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 5)
        .frame(height: 18)
        .foregroundStyle(filled ? t.onFg : t.fg)
        .background(filled ? color : Color.clear)
        .overlay {
            Rectangle().strokeBorder(color, lineWidth: 1)
        }
    }
}

/// Small square uppercase badge (mode tags such as BLAME, 3-WAY MERGE).
struct AppBadge: View {
    let text: String
    let color: Color?
    let filled: Bool

    @Environment(\.appTheme) private var t

    init(_ text: String, color: Color? = nil, filled: Bool = false) {
        self.text = text
        self.color = color
        self.filled = filled
    }

    var body: some View {
        let c: Color = color ?? t.fg
        Text(text)
            .font(.system(size: 9.5, weight: .bold))
            .textCase(.uppercase)
            .tracking(AppFont.buttonTracking)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .frame(height: 18)
            .foregroundStyle(filled ? t.onFg : c)
            .background(filled ? c : Color.clear)
            .overlay {
                Rectangle().strokeBorder(c, lineWidth: 1)
            }
            .fixedSize()
    }
}

/// 6px square status dot.
struct AppStatusDot: View {
    let color: Color

    var body: some View {
        Rectangle().fill(color).frame(width: 6, height: 6)
    }
}

/// Selected-row treatment: selection fill plus a 2px fg bar on the left edge.
struct AppRowBackground: View {
    let selected: Bool
    let hovered: Bool

    @Environment(\.appTheme) private var t

    init(selected: Bool, hovered: Bool = false) {
        self.selected = selected
        self.hovered = hovered
    }

    var body: some View {
        let fill: Color = selected ? t.selection : (hovered ? t.raised : Color.clear)
        Rectangle()
            .fill(fill)
            .overlay(alignment: .leading) {
                if selected {
                    Rectangle().fill(t.fg).frame(width: 2)
                }
            }
    }
}

/// Simple text tab bar: muted labels, active tab fg with a 2px underline.
struct AppTabBar<Value: Hashable>: View {
    @Binding var selection: Value
    let tabs: [(Value, String)]

    @Environment(\.appTheme) private var t

    init(selection: Binding<Value>, tabs: [(Value, String)]) {
        self._selection = selection
        self.tabs = tabs
    }

    var body: some View {
        HStack(spacing: 18) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { _, tab in
                let active: Bool = tab.0 == selection
                Button {
                    selection = tab.0
                } label: {
                    Text(tab.1)
                        .font(.system(size: 10.5, weight: .semibold))
                        .textCase(.uppercase)
                        .tracking(AppFont.labelTracking)
                        .lineLimit(1)
                        .foregroundStyle(active ? t.fg : t.muted)
                        .padding(.vertical, 8)
                        .overlay(alignment: .bottom) {
                            if active {
                                Rectangle().fill(t.fg).frame(height: 2)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

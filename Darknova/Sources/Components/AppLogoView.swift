import SwiftUI

/// The app mark: a sharp four-point star with a diamond core (even-odd hole).
/// Geometry from the 1024-unit logo SVG, normalised to the star's 672-unit bounding box.
public struct AppLogoShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let originX = rect.midX - side / 2
        let originY = rect.midY - side / 2

        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: originX + (x - 176) / 672 * side, y: originY + (y - 176) / 672 * side)
        }

        var path = Path()
        // Four-point star
        path.move(to: point(512, 176))
        path.addLine(to: point(566, 458))
        path.addLine(to: point(848, 512))
        path.addLine(to: point(566, 566))
        path.addLine(to: point(512, 848))
        path.addLine(to: point(458, 566))
        path.addLine(to: point(176, 512))
        path.addLine(to: point(458, 458))
        path.closeSubpath()
        // Diamond core
        path.move(to: point(512, 452))
        path.addLine(to: point(572, 512))
        path.addLine(to: point(512, 572))
        path.addLine(to: point(452, 512))
        path.closeSubpath()
        return path
    }
}

/// In-app logo: the star in the foreground colour, no background square.
public struct AppLogoView: View {
    public var size: CGFloat
    public var color: Color?

    @Environment(\.appTheme) private var theme

    public init(size: CGFloat = 24, color: Color? = nil) {
        self.size = size
        self.color = color
    }

    public var body: some View {
        AppLogoShape()
            .fill(color ?? theme.fg, style: FillStyle(eoFill: true))
            .frame(width: size, height: size)
            .accessibilityLabel("Darknova")
    }
}

import SwiftUI

public struct OpenKrakenLogoView: View {
    public var size: CGFloat = 24
    public var bare: Bool = false

    public init(size: CGFloat = 24, bare: Bool = false) {
        self.size = size
        self.bare = bare
    }

    public var body: some View {
        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 64.0
            let scale = CGAffineTransform(scaleX: s, y: s)

            if !bare {
                let bgRect = CGRect(x: 2, y: 2, width: 60, height: 60)
                let bgPath = Path(roundedRect: bgRect, cornerRadius: 15).applying(scale)
                ctx.fill(bgPath, with: .color(Color(hex: "#141923")))
                ctx.stroke(bgPath, with: .color(Color(hex: "#2a3646")), lineWidth: max(1, s))
            }

            let tealGrad = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [Color(hex: "#2ee6c5"), Color(hex: "#1fb59b"), Color(hex: "#148f79")]),
                startPoint: CGPoint(x: 16 * s, y: 10 * s),
                endPoint: CGPoint(x: 48 * s, y: 54 * s)
            )
            let cyan = Color(hex: "#26c6da")
            let darkBg = Color(hex: "#141923")

            // Outer tentacles
            var outer = Path()
            outer.move(to: CGPoint(x: 21.5, y: 34.5))
            outer.addCurve(to: CGPoint(x: 14, y: 47.2), control1: CGPoint(x: 18, y: 39), control2: CGPoint(x: 14, y: 42.2))
            outer.move(to: CGPoint(x: 42.5, y: 34.5))
            outer.addCurve(to: CGPoint(x: 50, y: 47.2), control1: CGPoint(x: 46, y: 39), control2: CGPoint(x: 50, y: 42.2))
            ctx.stroke(outer.applying(scale), with: .color(cyan), style: StrokeStyle(lineWidth: 3.2 * s, lineCap: .round))

            // Inner tentacles
            var inner = Path()
            inner.move(to: CGPoint(x: 27.5, y: 36.5))
            inner.addCurve(to: CGPoint(x: 24.5, y: 50.5), control1: CGPoint(x: 27.5, y: 41.5), control2: CGPoint(x: 24.5, y: 44.5))
            inner.move(to: CGPoint(x: 36.5, y: 36.5))
            inner.addCurve(to: CGPoint(x: 39.5, y: 50.5), control1: CGPoint(x: 36.5, y: 41.5), control2: CGPoint(x: 39.5, y: 44.5))
            ctx.stroke(inner.applying(scale), with: tealGrad, style: StrokeStyle(lineWidth: 3.2 * s, lineCap: .round))

            // Center merge rail
            var center = Path()
            center.move(to: CGPoint(x: 32, y: 37))
            center.addLine(to: CGPoint(x: 32, y: 43.5))
            ctx.stroke(center.applying(scale), with: .color(Color(hex: "#2ee6c5").opacity(0.85)), style: StrokeStyle(lineWidth: 2.4 * s, lineCap: .round))

            // Kraken dome
            var dome = Path()
            dome.move(to: CGPoint(x: 17.5, y: 28))
            dome.addCurve(to: CGPoint(x: 32, y: 12), control1: CGPoint(x: 17.5, y: 18.8), control2: CGPoint(x: 23.9, y: 12))
            dome.addCurve(to: CGPoint(x: 46.5, y: 28), control1: CGPoint(x: 40.1, y: 12), control2: CGPoint(x: 46.5, y: 18.8))
            dome.addCurve(to: CGPoint(x: 32, y: 38), control1: CGPoint(x: 46.5, y: 33.5), control2: CGPoint(x: 41, y: 38))
            dome.addCurve(to: CGPoint(x: 17.5, y: 28), control1: CGPoint(x: 23, y: 38), control2: CGPoint(x: 17.5, y: 33.5))
            ctx.fill(dome.applying(scale), with: tealGrad)

            // Eyes
            let eyeL = Path(ellipseIn: CGRect(x: 23.3, y: 23.8, width: 5.4, height: 5.4)).applying(scale)
            let eyeR = Path(ellipseIn: CGRect(x: 35.3, y: 23.8, width: 5.4, height: 5.4)).applying(scale)
            ctx.fill(eyeL, with: .color(darkBg))
            ctx.fill(eyeR, with: .color(darkBg))

            // Commit nodes
            for (x, y, r, col) in [(14.0, 47.2, 3.6, cyan), (50.0, 47.2, 3.6, cyan), (24.5, 50.5, 3.4, Color(hex: "#2ee6c5")), (39.5, 50.5, 3.4, Color(hex: "#2ee6c5"))] {
                let node = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)).applying(scale)
                ctx.fill(node, with: .color(darkBg))
                ctx.stroke(node, with: .color(col), lineWidth: 2.3 * s)
            }
            let centerNode = Path(ellipseIn: CGRect(x: 29.4, y: 41.4, width: 5.2, height: 5.2)).applying(scale)
            ctx.fill(centerNode, with: .color(Color(hex: "#2ee6c5")))
        }
        .frame(width: size, height: size)
    }
}

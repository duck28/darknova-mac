import SwiftUI
import AppKit

public struct SeaCreatureItem: Identifiable {
    public let id: String
    public let label: String
}

public let seaCreaturesList: [SeaCreatureItem] = [
    SeaCreatureItem(id: "octopus", label: "Octopus"),
    SeaCreatureItem(id: "manta", label: "Manta Ray"),
    SeaCreatureItem(id: "turtle", label: "Sea Turtle"),
    SeaCreatureItem(id: "orca", label: "Orca"),
    SeaCreatureItem(id: "shark", label: "Hammerhead"),
    SeaCreatureItem(id: "jellyfish", label: "Jellyfish"),
    SeaCreatureItem(id: "seahorse", label: "Seahorse"),
    SeaCreatureItem(id: "nautilus", label: "Nautilus"),
]

public let profileColorSwatches: [String] = [
    "#1fb59b", "#26c6da", "#a87ffb", "#54a0ff",
    "#4cd964", "#ff9f43", "#f368e0", "#ff6b6b"
]

public struct SeaCreatureGlyphView: View {
    public let creatureId: String
    public var size: CGFloat = 18

    public init(creatureId: String, size: CGFloat = 18) {
        self.creatureId = creatureId
        self.size = size
    }

    public var body: some View {
        Canvas { ctx, canvasSize in
            let s = min(canvasSize.width, canvasSize.height) / 24.0
            let scale = CGAffineTransform(scaleX: s, y: s)
            let dark = Color(hex: "#141923")

            switch creatureId {
            case "manta":
                var wing = Path()
                wing.move(to: CGPoint(x: 12, y: 5))
                wing.addCurve(to: CGPoint(x: 20.5, y: 11.2), control1: CGPoint(x: 14.8, y: 7.5), control2: CGPoint(x: 18.2, y: 8.2))
                wing.addCurve(to: CGPoint(x: 13, y: 16.8), control1: CGPoint(x: 17.2, y: 12.6), control2: CGPoint(x: 15.2, y: 14.3))
                wing.addLine(to: CGPoint(x: 12, y: 20.5))
                wing.addLine(to: CGPoint(x: 11, y: 16.8))
                wing.addCurve(to: CGPoint(x: 3.5, y: 11.2), control1: CGPoint(x: 8.8, y: 14.3), control2: CGPoint(x: 6.8, y: 12.6))
                wing.addCurve(to: CGPoint(x: 12, y: 5), control1: CGPoint(x: 5.8, y: 8.2), control2: CGPoint(x: 9.2, y: 7.5))
                ctx.fill(wing.applying(scale), with: .color(.white))
                ctx.fill(Path(ellipseIn: CGRect(x: 9.2, y: 9.4, width: 1.6, height: 1.6)).applying(scale), with: .color(dark))
                ctx.fill(Path(ellipseIn: CGRect(x: 13.2, y: 9.4, width: 1.6, height: 1.6)).applying(scale), with: .color(dark))

            case "turtle":
                ctx.fill(Path(ellipseIn: CGRect(x: 7.4, y: 7.3, width: 9.2, height: 11)).applying(scale), with: .color(.white))
                ctx.fill(Path(ellipseIn: CGRect(x: 9.9, y: 3.4, width: 4.2, height: 4.2)).applying(scale), with: .color(.white))
                var flippers = Path()
                flippers.move(to: CGPoint(x: 7.5, y: 10)); flippers.addLine(to: CGPoint(x: 4.5, y: 10.5))
                flippers.move(to: CGPoint(x: 16.5, y: 10)); flippers.addLine(to: CGPoint(x: 19.5, y: 10.5))
                flippers.move(to: CGPoint(x: 8.4, y: 16.5)); flippers.addLine(to: CGPoint(x: 6.5, y: 19))
                flippers.move(to: CGPoint(x: 15.6, y: 16.5)); flippers.addLine(to: CGPoint(x: 17.5, y: 19))
                ctx.stroke(flippers.applying(scale), with: .color(.white), style: StrokeStyle(lineWidth: 2 * s, lineCap: .round))

            case "orca":
                var body = Path()
                body.move(to: CGPoint(x: 4.5, y: 14.5))
                body.addCurve(to: CGPoint(x: 14.8, y: 8.2), control1: CGPoint(x: 6.5, y: 9.8), control2: CGPoint(x: 10.5, y: 7.5))
                body.addCurve(to: CGPoint(x: 20, y: 13.8), control1: CGPoint(x: 17.6, y: 8.7), control2: CGPoint(x: 19.8, y: 11))
                body.addCurve(to: CGPoint(x: 4.5, y: 14.5), control1: CGPoint(x: 16, y: 16), control2: CGPoint(x: 8, y: 16.2))
                ctx.fill(body.applying(scale), with: .color(.white))
                var fin = Path()
                fin.move(to: CGPoint(x: 11.5, y: 8.2)); fin.addLine(to: CGPoint(x: 12.8, y: 4.2)); fin.addLine(to: CGPoint(x: 14.8, y: 8.3)); fin.closeSubpath()
                fin.move(to: CGPoint(x: 5, y: 14.2)); fin.addLine(to: CGPoint(x: 3.2, y: 11.8)); fin.addLine(to: CGPoint(x: 3.5, y: 16.2)); fin.closeSubpath()
                ctx.fill(fin.applying(scale), with: .color(.white))
                ctx.fill(Path(ellipseIn: CGRect(x: 14.9, y: 10.4, width: 2.6, height: 1.6)).applying(scale), with: .color(dark))

            case "shark":
                var head = Path(roundedRect: CGRect(x: 5.5, y: 5.4, width: 13, height: 3.2), cornerRadius: 1.4)
                var torso = Path()
                torso.move(to: CGPoint(x: 10, y: 8.5)); torso.addLine(to: CGPoint(x: 14, y: 8.5))
                torso.addLine(to: CGPoint(x: 14, y: 15.5)); torso.addLine(to: CGPoint(x: 17.2, y: 19.2))
                torso.addLine(to: CGPoint(x: 12, y: 17.5)); torso.addLine(to: CGPoint(x: 6.8, y: 19.2))
                torso.addLine(to: CGPoint(x: 10, y: 15.5)); torso.closeSubpath()
                ctx.fill(head.applying(scale), with: .color(.white))
                ctx.fill(torso.applying(scale), with: .color(.white))
                ctx.fill(Path(ellipseIn: CGRect(x: 6.4, y: 6.3, width: 1.4, height: 1.4)).applying(scale), with: .color(dark))
                ctx.fill(Path(ellipseIn: CGRect(x: 16.2, y: 6.3, width: 1.4, height: 1.4)).applying(scale), with: .color(dark))

            case "jellyfish":
                let bell = Path(roundedRect: CGRect(x: 6.2, y: 5, width: 11.6, height: 7.4), cornerRadius: 5.5)
                ctx.fill(bell.applying(scale), with: .color(.white))
                var legs = Path()
                legs.move(to: CGPoint(x: 8.5, y: 13.2)); legs.addLine(to: CGPoint(x: 8.1, y: 19.5))
                legs.move(to: CGPoint(x: 12, y: 13.2)); legs.addLine(to: CGPoint(x: 12, y: 20))
                legs.move(to: CGPoint(x: 15.5, y: 13.2)); legs.addLine(to: CGPoint(x: 15.9, y: 19.5))
                ctx.stroke(legs.applying(scale), with: .color(.white), style: StrokeStyle(lineWidth: 1.7 * s, lineCap: .round))

            case "seahorse":
                var body = Path()
                body.move(to: CGPoint(x: 12.8, y: 4.6))
                body.addCurve(to: CGPoint(x: 13.8, y: 11), control1: CGPoint(x: 16, y: 5.2), control2: CGPoint(x: 15, y: 9))
                body.addCurve(to: CGPoint(x: 11.5, y: 19.4), control1: CGPoint(x: 15.8, y: 13.5), control2: CGPoint(x: 14.2, y: 19))
                body.addCurve(to: CGPoint(x: 11.2, y: 17.1), control1: CGPoint(x: 9.2, y: 19), control2: CGPoint(x: 9.8, y: 16.2))
                ctx.stroke(body.applying(scale), with: .color(.white), style: StrokeStyle(lineWidth: 2.3 * s, lineCap: .round))
                var snout = Path()
                snout.move(to: CGPoint(x: 15.2, y: 6.8)); snout.addLine(to: CGPoint(x: 18.2, y: 7.2)); snout.addLine(to: CGPoint(x: 15.2, y: 8.3)); snout.closeSubpath()
                ctx.fill(snout.applying(scale), with: .color(.white))

            case "nautilus":
                var spiral = Path()
                spiral.addArc(center: CGPoint(x: 12, y: 12), radius: 7, startAngle: .degrees(0), endAngle: .degrees(270), clockwise: false)
                spiral.addArc(center: CGPoint(x: 11.5, y: 11.5), radius: 4, startAngle: .degrees(270), endAngle: .degrees(120), clockwise: false)
                ctx.stroke(spiral.applying(scale), with: .color(.white), style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round))
                ctx.fill(Path(ellipseIn: CGRect(x: 10.2, y: 10.8, width: 2.4, height: 2.4)).applying(scale), with: .color(.white))

            default: // "octopus"
                let dome = Path(roundedRect: CGRect(x: 6.5, y: 4.5, width: 11, height: 9.8), cornerRadius: 5.2)
                ctx.fill(dome.applying(scale), with: .color(.white))
                ctx.fill(Path(ellipseIn: CGRect(x: 8.7, y: 8.9, width: 2.2, height: 2.2)).applying(scale), with: .color(dark))
                ctx.fill(Path(ellipseIn: CGRect(x: 13.1, y: 8.9, width: 2.2, height: 2.2)).applying(scale), with: .color(dark))
                var legs = Path()
                legs.move(to: CGPoint(x: 8.5, y: 13.8)); legs.addLine(to: CGPoint(x: 5.8, y: 19))
                legs.move(to: CGPoint(x: 10.8, y: 14.2)); legs.addLine(to: CGPoint(x: 9.8, y: 20))
                legs.move(to: CGPoint(x: 13.2, y: 14.2)); legs.addLine(to: CGPoint(x: 14.2, y: 20))
                legs.move(to: CGPoint(x: 15.5, y: 13.8)); legs.addLine(to: CGPoint(x: 18.2, y: 19))
                ctx.stroke(legs.applying(scale), with: .color(.white), style: StrokeStyle(lineWidth: 1.7 * s, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
    }
}

public struct ProfileAvatarView: View {
    public let profile: ProfileConfig?
    public var size: CGFloat = 20

    public init(profile: ProfileConfig?, size: CGFloat = 20) {
        self.profile = profile
        self.size = size
    }

    public var body: some View {
        let colorHex = profile?.avatarColor ?? "#1fb59b"
        let kind = profile?.avatarType ?? .creature

        if kind == .photo, let dataUrl = profile?.avatarPhoto, let img = decodeImage(dataUrl) {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else if kind == .creature {
            ZStack {
                Circle().fill(Color(hex: colorHex))
                SeaCreatureGlyphView(creatureId: profile?.avatarCreature ?? "octopus", size: size * 0.82)
            }
            .frame(width: size, height: size)
        } else {
            let letter = String((profile?.name.first ?? "P")).uppercased()
            ZStack {
                Circle().fill(Color(hex: colorHex))
                Text(letter)
                    .font(.system(size: max(9, size * 0.52), weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
        }
    }

    private func decodeImage(_ dataUrl: String) -> NSImage? {
        guard let comma = dataUrl.firstIndex(of: ",") else { return nil }
        let b64 = String(dataUrl[dataUrl.index(after: comma)...])
        guard let data = Data(base64Encoded: b64) else { return nil }
        return NSImage(data: data)
    }
}

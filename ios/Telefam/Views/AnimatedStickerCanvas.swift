import SwiftUI

func telefamColorFromHex(_ raw: String?) -> Color? {
    guard let raw else { return nil }
    var hex = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if hex.hasPrefix("#") { hex.removeFirst() }
    if hex.count == 6, let val = UInt32(hex, radix: 16) {
        return Color(hex: val)
    }
    if hex.count == 8, let val = UInt32(hex, radix: 16) {
        let a = Double((val >> 24) & 0xFF) / 255.0
        return Color(hex: val & 0xFFFFFF, alpha: a)
    }
    return nil
}

struct AnimatedStickerCanvas: View {
    let preset: String
    let emoji: String
    let primaryHex: String?
    let secondaryHex: String?
    let accentHex: String?
    var size: CGFloat = 116
    var paused: Bool = false

    private var primaryColor: Color { telefamColorFromHex(primaryHex) ?? Color(hex: 0x3B82F6) }
    private var secondaryColor: Color { telefamColorFromHex(secondaryHex) ?? Color(hex: 0x9333EA) }
    private var accentColor: Color { telefamColorFromHex(accentHex) ?? Color(hex: 0x22C55E) }

    var body: some View {
        TimelineView(.animation(paused: paused)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            if preset == "pigeon_wave" || preset == "greeting" {
                pigeonWaveCanvas(t: t)
                    .frame(width: size, height: size)
            } else {
                stickerMotionCanvas(t: t)
                    .frame(width: size, height: size)
            }
        }
        .background(Color.clear)
    }

    private func pigeonWaveCanvas(t: TimeInterval) -> some View {
        let bob = CGFloat(sin(t * 3.1)) * (size * 0.025)
        let wingAngle = sin(t * 6.4) * 18.0
        let eyeBlink = abs(sin(t * 0.9)) < 0.08

        return Canvas { context, canvasSize in
            let w = canvasSize.width
            let h = canvasSize.height
            let cx = w * 0.50
            let cy = h * 0.52 + bob

            // Purple shirt torso
            var shirt = Path()
            shirt.move(to: CGPoint(x: cx - w * 0.24, y: cy + h * 0.14))
            shirt.addQuadCurve(
                to: CGPoint(x: cx + w * 0.24, y: cy + h * 0.14),
                control: CGPoint(x: cx, y: cy + h * 0.04)
            )
            shirt.addLine(to: CGPoint(x: cx + w * 0.28, y: cy + h * 0.39))
            shirt.addQuadCurve(
                to: CGPoint(x: cx - w * 0.28, y: cy + h * 0.39),
                control: CGPoint(x: cx, y: cy + h * 0.44)
            )
            shirt.closeSubpath()
            context.fill(shirt, with: .color(secondaryColor))
            context.stroke(shirt, with: .color(.white.opacity(0.65)), lineWidth: 1.5)

            // Green scarf + dangling tail
            let scarfRect = CGRect(x: cx - w * 0.21, y: cy + h * 0.05, width: w * 0.42, height: h * 0.11)
            context.fill(Path(roundedRect: scarfRect, cornerRadius: h * 0.055), with: .color(accentColor))
            var scarfTail = Path()
            scarfTail.move(to: CGPoint(x: cx + w * 0.05, y: cy + h * 0.13))
            scarfTail.addLine(to: CGPoint(x: cx + w * 0.15, y: cy + h * 0.29))
            scarfTail.addLine(to: CGPoint(x: cx + w * 0.02, y: cy + h * 0.28))
            scarfTail.closeSubpath()
            context.fill(scarfTail, with: .color(accentColor.opacity(0.92)))

            // Blue pigeon head & neck
            let headRect = CGRect(x: cx - w * 0.17, y: cy - h * 0.30, width: w * 0.34, height: h * 0.38)
            context.fill(Path(ellipseIn: headRect), with: .color(primaryColor))
            context.stroke(Path(ellipseIn: headRect), with: .color(.white.opacity(0.65)), lineWidth: 1.5)

            // Light chest highlight
            let bellyRect = CGRect(x: cx - w * 0.11, y: cy - h * 0.05, width: w * 0.22, height: h * 0.13)
            context.fill(Path(ellipseIn: bellyRect), with: .color(Color(hex: 0x93C5FD).opacity(0.75)))

            // Eyes
            if eyeBlink {
                var lEye = Path()
                lEye.move(to: CGPoint(x: cx - w * 0.08, y: cy - h * 0.15))
                lEye.addLine(to: CGPoint(x: cx - w * 0.02, y: cy - h * 0.15))
                context.stroke(lEye, with: .color(.black), lineWidth: 2)
                var rEye = Path()
                rEye.move(to: CGPoint(x: cx + w * 0.03, y: cy - h * 0.15))
                rEye.addLine(to: CGPoint(x: cx + w * 0.09, y: cy - h * 0.15))
                context.stroke(rEye, with: .color(.black), lineWidth: 2)
            } else {
                let lOuter = CGRect(x: cx - w * 0.10, y: cy - h * 0.19, width: w * 0.075, height: h * 0.085)
                let rOuter = CGRect(x: cx + w * 0.03, y: cy - h * 0.19, width: w * 0.075, height: h * 0.085)
                context.fill(Path(ellipseIn: lOuter), with: .color(.orange))
                context.fill(Path(ellipseIn: rOuter), with: .color(.orange))
                let lPupil = CGRect(x: cx - w * 0.075, y: cy - h * 0.165, width: w * 0.035, height: h * 0.04)
                let rPupil = CGRect(x: cx + w * 0.045, y: cy - h * 0.165, width: w * 0.035, height: h * 0.04)
                context.fill(Path(ellipseIn: lPupil), with: .color(.black))
                context.fill(Path(ellipseIn: rPupil), with: .color(.black))
            }

            // Beak
            var beak = Path()
            beak.move(to: CGPoint(x: cx - w * 0.03, y: cy - h * 0.12))
            beak.addLine(to: CGPoint(x: cx + w * 0.045, y: cy - h * 0.10))
            beak.addLine(to: CGPoint(x: cx - w * 0.01, y: cy - h * 0.04))
            beak.closeSubpath()
            context.fill(beak, with: .color(Color(hex: 0xF59E0B)))

            // Waving right wing/hand
            var waveCtx = context
            let pivot = CGPoint(x: cx - w * 0.20, y: cy + h * 0.14)
            waveCtx.translateBy(x: pivot.x, y: pivot.y)
            waveCtx.rotate(by: .degrees(wingAngle - 22))
            let wingRect = CGRect(x: -w * 0.08, y: -h * 0.25, width: w * 0.14, height: h * 0.24)
            waveCtx.fill(Path(roundedRect: wingRect, cornerRadius: w * 0.07), with: .color(Color(hex: 0xFDBA74)))
            waveCtx.stroke(Path(roundedRect: wingRect, cornerRadius: w * 0.07), with: .color(.white.opacity(0.65)), lineWidth: 1.4)
        }
    }

    private func stickerMotionCanvas(t: TimeInterval) -> some View {
        let bounceY: CGFloat
        let scale: CGFloat
        let rotation: Double

        switch preset {
        case "bounce":
            bounceY = -abs(CGFloat(sin(t * 4.5))) * size * 0.10
            scale = 1.0 + CGFloat(cos(t * 4.5)) * 0.05
            rotation = 0
        case "pulse":
            bounceY = 0
            scale = 1.0 + CGFloat(sin(t * 4.0)) * 0.11
            rotation = 0
        case "spin", "orbit":
            bounceY = CGFloat(sin(t * 2.8)) * size * 0.04
            scale = 1.0
            rotation = (t * 65.0).truncatingRemainder(dividingBy: 360.0)
        case "wiggle", "wave":
            bounceY = CGFloat(sin(t * 3.0)) * size * 0.03
            scale = 1.03
            rotation = sin(t * 6.5) * 12.0
        default:
            bounceY = CGFloat(sin(t * 3.4)) * size * 0.045
            scale = 1.0 + CGFloat(sin(t * 2.4)) * 0.04
            rotation = sin(t * 2.2) * 5.0
        }

        return ZStack {
            Canvas { context, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                for i in 0..<5 {
                    let ang = t * 1.9 + Double(i) * (2.0 * .pi / 5.0)
                    let rx = w * 0.5 + CGFloat(cos(ang)) * w * 0.36
                    let ry = h * 0.5 + CGFloat(sin(ang)) * h * 0.36
                    let r = w * 0.035 * CGFloat(0.75 + 0.35 * sin(t * 4.0 + Double(i)))
                    let c = i % 2 == 0 ? accentColor : primaryColor
                    context.fill(Path(ellipseIn: CGRect(x: rx - r, y: ry - r, width: r * 2, height: r * 2)), with: .color(c.opacity(0.65)))
                }
                let haloRect = CGRect(x: w * 0.16, y: h * 0.16, width: w * 0.68, height: h * 0.68)
                context.stroke(
                    Path(ellipseIn: haloRect),
                    with: .linearGradient(
                        Gradient(colors: [primaryColor.opacity(0.6), secondaryColor.opacity(0.6)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: w, y: h)
                    ),
                    lineWidth: 2.0
                )
            }
            Text(emoji.isEmpty ? "✨" : emoji)
                .font(.system(size: size * 0.52))
                .scaleEffect(scale)
                .rotationEffect(.degrees(rotation))
                .offset(y: bounceY)
        }
    }
}

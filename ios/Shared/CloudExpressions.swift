import SwiftUI

// The cloud acting things out: one expression per symptom and per cycle
// phase. Features are drawn bigger than the resting face so they still
// read on a 60-point cloud.
extension FuzzyCloud {
    func drawExpression(in context: inout GraphicsContext, w: CGFloat, h: CGFloat) {
        let ink = GraphicsContext.Shading.color(CloudPalette.eye)
        let tear = Color(red: 0.49, green: 0.72, blue: 0.95)
        let hot = Color(red: 0.93, green: 0.42, blue: 0.48)
        let line = StrokeStyle(lineWidth: max(1.3, w * 0.026), lineCap: .round, lineJoin: .round)
        let thin = StrokeStyle(lineWidth: max(1, w * 0.018), lineCap: .round, lineJoin: .round)
        let left = w * 0.37, right = w * 0.63, eyeY = h * 0.43

        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w * x, y: h * y) }
        func stroke(_ points: [CGPoint], _ style: StrokeStyle? = nil, _ shading: GraphicsContext.Shading? = nil) {
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: shading ?? ink, style: style ?? line)
        }
        func curve(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ style: StrokeStyle? = nil) {
            var path = Path()
            path.move(to: a)
            path.addQuadCurve(to: b, control: c)
            context.stroke(path, with: ink, style: style ?? line)
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ rw: CGFloat, _ rh: CGFloat, _ color: Color) {
            context.fill(Path(ellipseIn: CGRect(x: x - rw, y: y - rh, width: rw * 2, height: rh * 2)), with: .color(color))
        }
        /// A glossy round eye, optionally glancing to one side.
        func eye(_ x: CGFloat, scale: CGFloat = 1, shine: CGFloat = 0) {
            let rw = w * 0.05 * scale, rh = h * 0.085 * scale
            oval(x, eyeY, rw, rh, CloudPalette.eye)
            oval(x + rw * (0.25 + shine), eyeY - rh * 0.35, rw * 0.42, rw * 0.42, .white)
            oval(x - rw * 0.35, eyeY + rh * 0.4, rw * 0.2, rw * 0.2, .white.opacity(0.85))
        }
        func blush(_ color: Color = CloudPalette.blush, size: CGFloat = 1, opacity: Double = 0.75) {
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: w * 0.018))
                for x in [w * 0.25, w * 0.75] {
                    layer.fill(Path(ellipseIn: CGRect(x: x - w * 0.065 * size, y: h * 0.56 - h * 0.045 * size, width: w * 0.13 * size, height: h * 0.09 * size)), with: .color(color.opacity(opacity)))
                }
            }
        }
        func drop(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: Color) {
            var path = Path()
            path.move(to: CGPoint(x: x, y: y - size * 1.3))
            path.addQuadCurve(to: CGPoint(x: x + size * 0.75, y: y + size * 0.3), control: CGPoint(x: x + size * 0.65, y: y - size * 0.35))
            path.addArc(center: CGPoint(x: x, y: y + size * 0.3), radius: size * 0.75, startAngle: .zero, endAngle: .degrees(180), clockwise: false)
            path.addQuadCurve(to: CGPoint(x: x, y: y - size * 1.3), control: CGPoint(x: x - size * 0.65, y: y - size * 0.35))
            context.fill(path, with: .color(color))
        }
        func sparkle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
            var path = Path()
            for i in 0..<8 {
                let angle = Double(i) * .pi / 4 - .pi / 2
                let length = i.isMultiple(of: 2) ? r : r * 0.36
                let point = CGPoint(x: x + cos(angle) * length, y: y + sin(angle) * length)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
            context.fill(path, with: .color(color))
        }
        func openMouth(_ rect: CGRect, tongue: Bool) {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY + rect.height * 0.9))
            context.fill(path, with: ink)
            guard tongue else { return }
            context.drawLayer { layer in
                layer.clip(to: path)
                layer.fill(Path(ellipseIn: CGRect(x: rect.midX - rect.width * 0.3, y: rect.midY + rect.height * 0.05, width: rect.width * 0.6, height: rect.height)), with: .color(hot))
            }
        }

        switch face {
        case .happy, .sleepy, .soft, .focused:
            break

        // Wide little pupils, worried brows, a wobbly mouth, one sweat drop.
        case .anxious:
            for x in [left, right] {
                oval(x, eyeY, w * 0.068, h * 0.105, CloudPalette.eye)
                oval(x, eyeY, w * 0.052, h * 0.084, .white)
                oval(x, eyeY, w * 0.022, h * 0.034, CloudPalette.eye)
            }
            stroke([p(0.29, 0.30), p(0.41, 0.25)], thin)
            stroke([p(0.71, 0.30), p(0.59, 0.25)], thin)
            stroke([p(0.42, 0.62), p(0.46, 0.585), p(0.50, 0.62), p(0.54, 0.585), p(0.58, 0.62)], thin)
            drop(w * 0.83, h * 0.35, w * 0.04, tear)

        // Looking down, frowning, with a tear.
        case .sad:
            for x in [left, right] { eye(x, scale: 0.95, shine: -0.3) }
            stroke([p(0.28, 0.35), p(0.41, 0.28)], thin)
            stroke([p(0.72, 0.35), p(0.59, 0.28)], thin)
            curve(p(0.43, 0.65), p(0.50, 0.56), p(0.57, 0.65))
            drop(left - w * 0.03, h * 0.62, w * 0.04, tear)

        // Brows down, cheeks red, steam coming off.
        case .angry:
            blush(hot, size: 1.15, opacity: 0.7)
            for x in [left, right] { eye(x, scale: 0.85) }
            stroke([p(0.27, 0.27), p(0.44, 0.37)])
            stroke([p(0.73, 0.27), p(0.56, 0.37)])
            curve(p(0.42, 0.64), p(0.50, 0.57), p(0.58, 0.64))
            for x in [0.07, 0.93] as [CGFloat] {
                let out: CGFloat = x < 0.5 ? -1 : 1
                curve(p(x, 0.27), p(x + 0.05 * out, 0.20), p(x, 0.14), thin)
                curve(p(x - 0.06 * out, 0.24), p(x - 0.01 * out, 0.17), p(x - 0.06 * out, 0.11), thin)
            }

        // Eyes squeezed shut, teeth together.
        case .ouch:
            blush(size: 1.1)
            stroke([p(0.31, 0.37), p(0.42, 0.43), p(0.31, 0.49)])
            stroke([p(0.69, 0.37), p(0.58, 0.43), p(0.69, 0.49)])
            stroke([p(0.40, 0.61), p(0.44, 0.65), p(0.48, 0.61), p(0.52, 0.65), p(0.56, 0.61), p(0.60, 0.65)], thin)

        // Cheeks blown right out, tiny mouth, glancing down at its tummy.
        case .puffed:
            for x in [left, right] { eye(x, scale: 0.85, shine: -0.45) }
            for x in [w * 0.25, w * 0.75] {
                oval(x, h * 0.585, w * 0.105, h * 0.115, CloudPalette.blush.opacity(0.55))
                oval(x - w * 0.025, h * 0.555, w * 0.03, h * 0.028, .white.opacity(0.7))
            }
            oval(w * 0.5, h * 0.60, w * 0.026, h * 0.034, CloudPalette.eye)

        // Swirly eyes and a bandage.
        case .dizzy:
            for x in [left, right] {
                var spiral = Path()
                for i in 0...40 {
                    let t = Double(i) / 40, angle = t * 4.4 * .pi
                    let point = CGPoint(x: x + cos(angle) * w * 0.066 * t, y: eyeY + sin(angle) * w * 0.066 * t)
                    if i == 0 { spiral.move(to: point) } else { spiral.addLine(to: point) }
                }
                context.stroke(spiral, with: ink, style: thin)
            }
            curve(p(0.44, 0.64), p(0.50, 0.58), p(0.56, 0.64))
            context.drawLayer { layer in
                layer.translateBy(x: w * 0.62, y: h * 0.16)
                layer.rotate(by: .degrees(24))
                let strip = CGRect(x: -w * 0.10, y: -h * 0.045, width: w * 0.20, height: h * 0.09)
                layer.fill(Path(roundedRect: strip, cornerRadius: h * 0.045), with: .color(Color(red: 0.95, green: 0.74, blue: 0.62)))
                layer.fill(Path(strip.insetBy(dx: w * 0.065, dy: h * 0.012)), with: .color(.white.opacity(0.65)))
            }

        // Heavy lids with bags under them, mid-yawn.
        case .exhausted:
            for x in [left, right] {
                var lower = Path()
                lower.move(to: CGPoint(x: x - w * 0.055, y: eyeY))
                lower.addLine(to: CGPoint(x: x + w * 0.055, y: eyeY))
                lower.addQuadCurve(to: CGPoint(x: x - w * 0.055, y: eyeY), control: CGPoint(x: x, y: eyeY + h * 0.14))
                context.fill(lower, with: ink)
                stroke([CGPoint(x: x - w * 0.07, y: eyeY), CGPoint(x: x + w * 0.07, y: eyeY)])
                var bag = Path()
                bag.move(to: CGPoint(x: x - w * 0.045, y: eyeY + h * 0.11))
                bag.addQuadCurve(to: CGPoint(x: x + w * 0.045, y: eyeY + h * 0.11), control: CGPoint(x: x, y: eyeY + h * 0.16))
                context.stroke(bag, with: .color(Color(red: 0.62, green: 0.56, blue: 0.80)), style: thin)
            }
            oval(w * 0.5, h * 0.64, w * 0.045, h * 0.07, CloudPalette.eye)
            oval(w * 0.5, h * 0.67, w * 0.027, h * 0.032, hot)
            for (x, y, s) in [(0.80, 0.16, 0.05), (0.92, 0.04, 0.07)] as [(CGFloat, CGFloat, CGFloat)] {
                stroke([p(x - s, y - s), p(x + s, y - s), p(x - s, y + s), p(x + s, y + s)], thin, .color(Color(red: 0.50, green: 0.44, blue: 0.72)))
            }

        // Heart eyes and its tongue out.
        case .craving:
            blush(size: 1.1)
            for x in [left, right] {
                let r = w * 0.062
                var heart = Path()
                heart.move(to: CGPoint(x: x, y: eyeY + r * 1.15))
                heart.addCurve(to: CGPoint(x: x, y: eyeY - r * 0.45), control1: CGPoint(x: x - r * 2, y: eyeY - r * 0.2), control2: CGPoint(x: x - r * 0.8, y: eyeY - r * 1.5))
                heart.addCurve(to: CGPoint(x: x, y: eyeY + r * 1.15), control1: CGPoint(x: x + r * 0.8, y: eyeY - r * 1.5), control2: CGPoint(x: x + r * 2, y: eyeY - r * 0.2))
                context.fill(heart, with: .color(hot))
            }
            curve(p(0.41, 0.57), p(0.50, 0.66), p(0.59, 0.57))
            let tongue = CGRect(x: w * 0.505, y: h * 0.605, width: w * 0.07, height: h * 0.10)
            context.fill(Path(roundedRect: tongue, cornerRadius: w * 0.035), with: .color(hot))

        // One eye bigger than the other, clenched teeth, a scribble overhead.
        case .frazzled:
            eye(left, scale: 1.25)
            eye(right, scale: 0.75)
            stroke([p(0.28, 0.26), p(0.42, 0.28)], thin)
            stroke([p(0.71, 0.29), p(0.58, 0.34)], thin)
            let teeth = CGRect(x: w * 0.41, y: h * 0.58, width: w * 0.18, height: h * 0.09)
            context.fill(Path(roundedRect: teeth, cornerRadius: h * 0.025), with: .color(.white))
            context.stroke(Path(roundedRect: teeth, cornerRadius: h * 0.025), with: ink, style: thin)
            for x in [0.455, 0.50, 0.545] as [CGFloat] { stroke([p(x, 0.58), p(x, 0.67)], StrokeStyle(lineWidth: max(0.7, w * 0.01))) }
            var scribble = Path()
            for i in 0...60 {
                let t = Double(i) / 60, angle = t * 7 * .pi
                let point = CGPoint(x: w * (0.36 + 0.28 * t) + cos(angle) * w * 0.05, y: h * 0.05 + sin(angle) * h * 0.07)
                if i == 0 { scribble.move(to: point) } else { scribble.addLine(to: point) }
            }
            context.stroke(scribble, with: .color(CloudPalette.eye.opacity(0.75)), style: thin)

        // MARK: Moods. Plain and bold, since they're shown small.

        // Low: looking down with a small frown.
        case .down:
            blush(opacity: 0.5)
            for x in [left, right] { eye(x, scale: 0.95, shine: -0.3) }
            curve(p(0.44, 0.63), p(0.50, 0.575), p(0.56, 0.63))

        // Okay: a straight little mouth.
        case .flat:
            blush(opacity: 0.6)
            for x in [left, right] { eye(x) }
            stroke([p(0.445, 0.60), p(0.555, 0.60)])

        // Good: open eyes and a proper smile.
        case .smiling:
            blush(size: 1.1)
            for x in [left, right] { eye(x) }
            curve(p(0.42, 0.565), p(0.50, 0.665), p(0.58, 0.565))

        // Great: eyes shut with joy, mouth wide open.
        case .beaming:
            blush(size: 1.25, opacity: 0.9)
            for x in [left, right] {
                curve(CGPoint(x: x - w * 0.06, y: eyeY + h * 0.03), CGPoint(x: x, y: eyeY - h * 0.10), CGPoint(x: x + w * 0.06, y: eyeY + h * 0.03))
            }
            openMouth(CGRect(x: w * 0.41, y: h * 0.545, width: w * 0.18, height: h * 0.09), tongue: true)

        // MARK: Phases

        // Menstrual: eyes closed, snug.
        case .cozy:
            blush(size: 1.2)
            for x in [left, right] {
                curve(CGPoint(x: x - w * 0.055, y: eyeY), CGPoint(x: x, y: eyeY + h * 0.09), CGPoint(x: x + w * 0.055, y: eyeY))
            }
            curve(p(0.46, 0.57), p(0.50, 0.60), p(0.54, 0.57), thin)

        // Follicular: a big open smile and a sprout on its head.
        case .sprouting:
            blush()
            for x in [left, right] { eye(x, scale: 1.1) }
            openMouth(CGRect(x: w * 0.43, y: h * 0.565, width: w * 0.14, height: h * 0.07), tongue: true)
            let green = Color(red: 0.50, green: 0.63, blue: 0.30)
            curve(p(0.50, 0.18), p(0.51, 0.12), p(0.50, 0.08), line)
            for side in [-1, 1] as [CGFloat] {
                var leaf = Path()
                leaf.move(to: p(0.50, 0.11))
                leaf.addQuadCurve(to: p(0.50 + 0.15 * side, 0.03), control: p(0.50 + 0.05 * side, -0.06))
                leaf.addQuadCurve(to: p(0.50, 0.11), control: p(0.50 + 0.13 * side, 0.16))
                context.fill(leaf, with: .color(green))
            }

        // Ovulation: starry eyes and sparkles.
        case .glowing:
            blush(size: 1.1)
            let gold = Color(red: 0.95, green: 0.70, blue: 0.22)
            for x in [left, right] {
                oval(x, eyeY, w * 0.062, h * 0.10, CloudPalette.eye)
                sparkle(x, eyeY, w * 0.05, Color(red: 1, green: 0.90, blue: 0.55))
            }
            curve(p(0.43, 0.56), p(0.50, 0.65), p(0.57, 0.56))
            sparkle(w * 0.90, h * 0.14, w * 0.06, gold)
            sparkle(w * 0.11, h * 0.18, w * 0.045, gold)

        // Luteal: half-lidded and a bit over it, under a moon.
        case .mellow:
            blush(opacity: 0.6)
            for x in [left, right] {
                var lower = Path()
                lower.move(to: CGPoint(x: x - w * 0.055, y: eyeY))
                lower.addLine(to: CGPoint(x: x + w * 0.055, y: eyeY))
                lower.addQuadCurve(to: CGPoint(x: x - w * 0.055, y: eyeY), control: CGPoint(x: x, y: eyeY + h * 0.17))
                context.fill(lower, with: ink)
                stroke([CGPoint(x: x - w * 0.07, y: eyeY), CGPoint(x: x + w * 0.07, y: eyeY)])
            }
            stroke([p(0.45, 0.60), p(0.55, 0.585)], thin)
            let moon = CGRect(x: w * 0.79, y: -h * 0.02, width: w * 0.19, height: w * 0.19)
            context.drawLayer { layer in
                layer.clip(to: Path(ellipseIn: moon.offsetBy(dx: -w * 0.065, dy: -w * 0.03)), options: .inverse)
                layer.fill(Path(ellipseIn: moon), with: .color(Color(red: 0.60, green: 0.50, blue: 0.82)))
            }
        }
    }
}

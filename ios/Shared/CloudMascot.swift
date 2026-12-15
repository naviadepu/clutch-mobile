import SwiftUI

// The Clutch cloud: a plush little cloud with paws and a pup, who has come
// down from the sky to live in a cozy home. Drawn entirely in code so it
// looks the same in the app and the widget. Shared by both.

enum CloudPalette {
    static let strawberry = Color(red: 0.976, green: 0.820, blue: 0.851)
    static let matcha = Color(red: 0.514, green: 0.561, blue: 0.345)
    static let ink = Color(red: 0.23, green: 0.18, blue: 0.16)
    static let blush = Color(red: 0.96, green: 0.62, blue: 0.70)
    /// The period pink the app uses (#E9A6BC).
    static let period = Color(red: 0.914, green: 0.651, blue: 0.737)
    static let fluff = Color(red: 1.0, green: 0.995, blue: 1.0)
    static let fluffShade = Color(red: 0.84, green: 0.81, blue: 0.95)
    static let eye = Color(red: 0.16, green: 0.14, blue: 0.30)
    static let pup = Color(red: 0.72, green: 0.55, blue: 0.40)

    static let wall = [Color(red: 0.99, green: 0.93, blue: 0.93), Color(red: 0.97, green: 0.87, blue: 0.89)]
    static let nightWall = [Color(red: 0.42, green: 0.38, blue: 0.56), Color(red: 0.33, green: 0.30, blue: 0.47)]
    static let floor = Color(red: 0.88, green: 0.76, blue: 0.70)
    static let sofa = [Color(red: 0.66, green: 0.71, blue: 0.50), Color(red: 0.51, green: 0.56, blue: 0.35)]
    static let wood = [Color(red: 0.86, green: 0.70, blue: 0.58), Color(red: 0.74, green: 0.57, blue: 0.45)]

    static func sky(_ sky: MascotScene.Sky) -> [Color] {
        switch sky {
        case .dawn: [Color(red: 1.0, green: 0.88, blue: 0.80), strawberry]
        case .day: [Color(red: 0.78, green: 0.88, blue: 0.98), Color(red: 0.96, green: 0.90, blue: 0.96)]
        case .dusk: [Color(red: 0.90, green: 0.66, blue: 0.76), Color(red: 1.0, green: 0.82, blue: 0.70)]
        case .night: [Color(red: 0.17, green: 0.17, blue: 0.33), Color(red: 0.36, green: 0.31, blue: 0.50)]
        }
    }
}

// MARK: - The cloud

/// The cloud on its own, any size: plush body, glossy eyes, blush, and
/// (optionally) two paws resting in front.
struct FuzzyCloud: View {
    enum Face: String, CaseIterable {
        case happy, sleepy, soft, focused
        // Acting out a symptom, then a cycle phase: see CloudExpressions.
        case anxious, sad, angry, ouch, puffed, dizzy, exhausted, craving, frazzled
        case cozy, sprouting, glowing, mellow
        // Moods that don't have a face above.
        case down, flat, smiling, beaming

        /// Mood 1 (awful) to 5 (great).
        static func mood(_ level: Int) -> Face {
            [.sad, .down, .flat, .smiling, .beaming][min(max(level, 1), 5) - 1]
        }

        /// The four resting faces the widget scenes use.
        var isResting: Bool {
            switch self {
            case .happy, .sleepy, .soft, .focused: true
            default: false
            }
        }
    }

    var face: Face = .happy
    /// Greyer on drizzly days.
    var gloomy = false
    var paws = true

    var body: some View {
        Canvas { context, size in
            // A margin so the outermost fur isn't clipped by the canvas.
            let m = size.width * CloudPaws.margin
            context.translateBy(x: m, y: m)
            let w = size.width - 2 * m, h = size.height - 2 * m
            let light = gloomy ? Color(red: 0.86, green: 0.87, blue: 0.92) : CloudPalette.fluff
            let shade = gloomy ? Color(red: 0.66, green: 0.68, blue: 0.78) : CloudPalette.fluffShade

            let puffs: [CGRect] = [
                CGRect(x: w * 0.03, y: h * 0.30, width: w * 0.42, height: h * 0.50),
                CGRect(x: w * 0.20, y: h * 0.02, width: w * 0.60, height: h * 0.72),
                CGRect(x: w * 0.55, y: h * 0.26, width: w * 0.42, height: h * 0.52),
                // A lumpy bottom, so it's puffy all the way round.
                CGRect(x: w * 0.06, y: h * 0.50, width: w * 0.36, height: h * 0.40),
                CGRect(x: w * 0.30, y: h * 0.52, width: w * 0.40, height: h * 0.42),
                CGRect(x: w * 0.58, y: h * 0.50, width: w * 0.36, height: h * 0.40),
            ]
            let base = CGRect(x: w * 0.12, y: h * 0.40, width: w * 0.76, height: h * 0.40)
            var body = Path(roundedRect: base, cornerRadius: h * 0.2)
            for puff in puffs { body.addEllipse(in: puff) }

            // Ground shadow and a soft glow: the fuzz you see around plush.
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: w * 0.04))
                layer.fill(Path(ellipseIn: CGRect(x: w * 0.12, y: h * 0.86, width: w * 0.76, height: h * 0.14)), with: .color(.black.opacity(0.18)))
            }
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: w * 0.025))
                layer.fill(body, with: .color(shade.opacity(0.55)))
            }

            // The body, lit from the top left.
            context.fill(body, with: .linearGradient(
                Gradient(colors: [light, light, shade]),
                startPoint: CGPoint(x: w * 0.3, y: 0), endPoint: CGPoint(x: w * 0.6, y: h)))

            // Each puff gets its own highlight, so it reads as round.
            for puff in puffs {
                let center = CGPoint(x: puff.minX + puff.width * 0.38, y: puff.minY + puff.height * 0.32)
                context.fill(Path(ellipseIn: puff.insetBy(dx: puff.width * 0.05, dy: puff.height * 0.05)), with: .radialGradient(
                    Gradient(colors: [light, light.opacity(0)]), center: center, startRadius: 0, endRadius: puff.width * 0.5))
            }

            // Fur: soft tufts all round the outline.
            var seed: UInt64 = 11
            func rand() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) % 1000) / 1000
            }
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: max(0.4, w * 0.004)))
                let tuft = max(1.4, w * 0.026)
                for puff in puffs {
                    for i in 0..<44 {
                        let angle = Double(i) / 44 * 2 * .pi + Double(rand()) * 0.15
                        let x = puff.midX + cos(angle) * puff.width / 2 * (0.97 + rand() * 0.05)
                        let y = puff.midY + sin(angle) * puff.height / 2 * (0.97 + rand() * 0.05)
                        let r = tuft * (0.6 + rand() * 0.7)
                        // Fur picks up the body's shading from top to bottom.
                        let t = min(1, max(0, (y / h - 0.5) / 0.45))
                        layer.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                   with: .color(t > 0.5 ? shade.opacity(0.75) : light))
                    }
                }
            }

            // Ambient shade along the bottom.
            context.drawLayer { layer in
                layer.clip(to: body)
                layer.addFilter(.blur(radius: w * 0.05))
                layer.fill(Path(ellipseIn: CGRect(x: w * 0.1, y: h * 0.82, width: w * 0.8, height: h * 0.3)), with: .color(shade.opacity(0.5)))
            }

            if face.isResting { drawFace(in: &context, w: w, h: h) }
            if paws { CloudPaws.draw(in: &context, w: w, h: h, light: light, shade: shade) }
            // Over the paws, so it can hold something in them.
            if !face.isResting { drawExpression(in: &context, w: w, h: h) }
        }
        .aspectRatio(1.3, contentMode: .fit)
    }

    private func drawFace(in context: inout GraphicsContext, w: CGFloat, h: CGFloat) {
        let eyeY = h * 0.45
        let eyeW = w * 0.075, eyeH = h * 0.12

        for x in [w * 0.39, w * 0.61] {
            switch face {
            case .sleepy:
                var lid = Path()
                lid.move(to: CGPoint(x: x - eyeW * 0.6, y: eyeY))
                lid.addQuadCurve(to: CGPoint(x: x + eyeW * 0.6, y: eyeY), control: CGPoint(x: x, y: eyeY + eyeH * 0.55))
                context.stroke(lid, with: .color(CloudPalette.eye), style: StrokeStyle(lineWidth: max(1, w * 0.016), lineCap: .round))
            default:
                let squint: CGFloat = face == .soft ? 0.82 : face == .focused ? 0.88 : 1
                let rect = CGRect(x: x - eyeW / 2, y: eyeY - eyeH / 2 * squint, width: eyeW, height: eyeH * squint)
                context.fill(Path(ellipseIn: rect), with: .linearGradient(
                    Gradient(colors: [CloudPalette.eye, Color(red: 0.42, green: 0.32, blue: 0.62)]),
                    startPoint: CGPoint(x: x, y: rect.minY + rect.height * 0.4), endPoint: CGPoint(x: x, y: rect.maxY)))
                // Two catchlights: the glossy look.
                let big = eyeW * 0.42, small = eyeW * 0.2
                context.fill(Path(ellipseIn: CGRect(x: x + eyeW * 0.02, y: rect.minY + rect.height * 0.12, width: big, height: big)), with: .color(.white))
                context.fill(Path(ellipseIn: CGRect(x: x - eyeW * 0.32, y: rect.maxY - rect.height * 0.36, width: small, height: small)), with: .color(.white.opacity(0.85)))
            }
        }

        // Blush, soft-edged.
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: w * 0.02))
            for x in [w * 0.29, w * 0.71] {
                layer.fill(Path(ellipseIn: CGRect(x: x - w * 0.055, y: h * 0.52, width: w * 0.11, height: h * 0.07)), with: .color(CloudPalette.blush.opacity(0.75)))
            }
        }

        var mouth = Path()
        let y = h * 0.55
        switch face {
        case .happy:
            mouth.move(to: CGPoint(x: w * 0.465, y: y))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.5, y: y + h * 0.008), control: CGPoint(x: w * 0.48, y: y + h * 0.04))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.535, y: y), control: CGPoint(x: w * 0.52, y: y + h * 0.04))
        case .soft:
            mouth.move(to: CGPoint(x: w * 0.475, y: y + h * 0.01))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.525, y: y + h * 0.01), control: CGPoint(x: w * 0.5, y: y + h * 0.035))
        case .focused:
            mouth.move(to: CGPoint(x: w * 0.48, y: y + h * 0.015))
            mouth.addQuadCurve(to: CGPoint(x: w * 0.52, y: y + h * 0.015), control: CGPoint(x: w * 0.5, y: y + h * 0.025))
        case .sleepy:
            let r = w * 0.012
            mouth.addEllipse(in: CGRect(x: w * 0.5 - r, y: y, width: r * 2, height: r * 2.4))
        default:
            break
        }
        context.stroke(mouth, with: .color(CloudPalette.eye), style: StrokeStyle(lineWidth: max(1, w * 0.013), lineCap: .round, lineJoin: .round))
    }
}

/// Two plush paws. Drawn inside the cloud, or on their own on top of a
/// blanket so the cloud looks tucked in.
struct CloudPaws: View {
    var gloomy = false

    var body: some View {
        Canvas { context, size in
            let light = gloomy ? Color(red: 0.86, green: 0.87, blue: 0.92) : CloudPalette.fluff
            let shade = gloomy ? Color(red: 0.66, green: 0.68, blue: 0.78) : CloudPalette.fluffShade
            // Same coordinates as inside the cloud, so a paws view the same
            // size as the cloud lines up exactly.
            let m = size.width * Self.margin
            context.translateBy(x: m, y: m)
            Self.draw(in: &context, w: size.width - 2 * m, h: size.height - 2 * m, light: light, shade: shade)
        }
        .aspectRatio(1.3, contentMode: .fit)
    }

    /// Inset shared with `FuzzyCloud`, as a share of the width.
    static let margin: CGFloat = 0.045

    static func draw(in context: inout GraphicsContext, w: CGFloat, h: CGFloat, light: Color, shade: Color) {
        for x in [w * 0.33, w * 0.67] {
            let rect = CGRect(x: x - w * 0.11, y: h * 0.66, width: w * 0.22, height: h * 0.19)
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: w * 0.012))
                layer.fill(Path(ellipseIn: rect.offsetBy(dx: 0, dy: h * 0.02)), with: .color(shade))
            }
            context.fill(Path(ellipseIn: rect), with: .radialGradient(
                Gradient(colors: [light, light, shade]),
                center: CGPoint(x: rect.midX - rect.width * 0.1, y: rect.minY + rect.height * 0.3),
                startRadius: 0, endRadius: rect.width * 0.62))
            // Toe lines.
            for dx in [-0.16, 0.16] {
                var toe = Path()
                toe.move(to: CGPoint(x: rect.midX + rect.width * dx, y: rect.maxY - rect.height * 0.05))
                toe.addLine(to: CGPoint(x: rect.midX + rect.width * dx, y: rect.maxY - rect.height * 0.28))
                context.stroke(toe, with: .color(shade), style: StrokeStyle(lineWidth: max(0.8, w * 0.008), lineCap: .round))
            }
        }
    }
}

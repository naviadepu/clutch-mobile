import SwiftUI

/// Draws in shares of a square, so a scene looks the same at any size.
struct Pen {
    var context: GraphicsContext
    let side: CGFloat

    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * side, y: y * side) }

    func rect(_ x: CGFloat, _ y: CGFloat, _ halfWidth: CGFloat, _ halfHeight: CGFloat) -> CGRect {
        CGRect(x: (x - halfWidth) * side, y: (y - halfHeight) * side, width: halfWidth * 2 * side, height: halfHeight * 2 * side)
    }

    /// Centered on `x`, `y`.
    func oval(_ x: CGFloat, _ y: CGFloat, _ halfWidth: CGFloat, _ halfHeight: CGFloat, _ color: Color, to shade: Color? = nil) {
        let r = rect(x, y, halfWidth, halfHeight)
        context.fill(Path(ellipseIn: r), with: paint(r, color, shade))
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ halfWidth: CGFloat, _ halfHeight: CGFloat, corner: CGFloat, _ color: Color, to shade: Color? = nil) {
        let r = rect(x, y, halfWidth, halfHeight)
        context.fill(Path(roundedRect: r, cornerRadius: corner * side, style: .continuous), with: paint(r, color, shade))
    }

    func line(_ points: [(CGFloat, CGFloat)], _ width: CGFloat, _ color: Color) {
        var path = Path()
        path.addLines(points.map { point($0.0, $0.1) })
        stroke(path, width, color)
    }

    func curve(_ a: (CGFloat, CGFloat), _ bend: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ width: CGFloat, _ color: Color) {
        var path = Path()
        path.move(to: point(a.0, a.1))
        path.addQuadCurve(to: point(b.0, b.1), control: point(bend.0, bend.1))
        stroke(path, width, color)
    }

    func shape(_ points: [(CGFloat, CGFloat)], _ color: Color) {
        var path = Path()
        path.addLines(points.map { point($0.0, $0.1) })
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }

    func heart(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        var path = Path()
        path.move(to: point(x, y + r))
        path.addCurve(to: point(x, y - r * 0.45), control1: point(x - r * 1.9, y - r * 0.1), control2: point(x - r * 0.8, y - r * 1.5))
        path.addCurve(to: point(x, y + r), control1: point(x + r * 0.8, y - r * 1.5), control2: point(x + r * 1.9, y - r * 0.1))
        context.fill(path, with: .color(color))
    }

    /// Two wisps of steam rising from a point.
    func steam(_ x: CGFloat, _ y: CGFloat, _ color: Color = .white) {
        for dx in [-0.025, 0.025] as [CGFloat] {
            var path = Path()
            path.move(to: point(x + dx, y))
            path.addCurve(to: point(x + dx, y - 0.1), control1: point(x + dx + 0.03, y - 0.035), control2: point(x + dx - 0.03, y - 0.065))
            stroke(path, 0.012, color.opacity(0.85))
        }
    }

    /// Draws with the paper turned about a point.
    func turned(_ degrees: Double, about x: CGFloat, _ y: CGFloat, _ draw: (Pen) -> Void) {
        var copy = context
        let center = point(x, y)
        copy.translateBy(x: center.x, y: center.y)
        copy.rotate(by: .degrees(degrees))
        copy.translateBy(x: -center.x, y: -center.y)
        draw(Pen(context: copy, side: side))
    }

    private func stroke(_ path: Path, _ width: CGFloat, _ color: Color) {
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: max(0.8, width * side), lineCap: .round, lineJoin: .round))
    }

    private func paint(_ r: CGRect, _ color: Color, _ shade: Color?) -> GraphicsContext.Shading {
        guard let shade else { return .color(color) }
        return .linearGradient(Gradient(colors: [color, shade]), startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY))
    }
}

/// The cloud's pup: a round plush puppy sitting up, drawn to match it.
struct CloudPup: View {
    enum Mood { case happy, calm, asleep }

    var mood: Mood = .happy
    /// Cucumber slices and a towel, for a spa night together.
    var spa = false

    private static let coat = Color(hex: 0xE3B587), shade = Color(hex: 0xC48F62), ear = Color(hex: 0xA8734A), cream = Color(hex: 0xFFF3E2)

    var body: some View {
        Canvas { context, size in
            let pen = Pen(context: context, side: min(size.width, size.height))
            // Ground shadow, tail, body.
            var soft = context
            soft.addFilter(.blur(radius: pen.side * 0.03))
            Pen(context: soft, side: pen.side).oval(0.5, 0.955, 0.32, 0.035, .black.opacity(0.18))
            pen.curve((0.74, 0.84), (0.95, 0.80), (0.90, 0.64), 0.085, Self.shade)
            pen.oval(0.5, 0.77, 0.27, 0.20, Self.coat, to: Self.shade)
            pen.oval(0.5, 0.80, 0.15, 0.15, Self.cream)
            for x in [0.35, 0.65] as [CGFloat] { pen.oval(x, 0.925, 0.105, 0.055, Self.cream, to: Color(hex: 0xEBCFB0)) }

            // Head, with a fluffy edge, then floppy ears.
            for i in 0..<26 {
                let angle = Double(i) / 26 * 2 * .pi
                pen.oval(0.5 + cos(angle) * 0.315, 0.38 + sin(angle) * 0.275, 0.034, 0.034, sin(angle) > 0.5 ? Color(hex: 0xD6A578) : Self.coat)
            }
            pen.oval(0.5, 0.38, 0.325, 0.285, Color(hex: 0xEBC196), to: Color(hex: 0xD6A578))
            pen.oval(0.5, 0.21, 0.07, 0.13, Self.cream.opacity(0.85))
            for (x, turn) in [(0.185, 14.0), (0.815, -14.0)] {
                pen.turned(turn, about: x, 0.38) { $0.oval(x, 0.40, 0.105, 0.215, Color(hex: 0xB98357), to: Self.ear) }
            }
            // Face.
            for x in [0.29, 0.71] as [CGFloat] { pen.oval(x, 0.48, 0.055, 0.035, CloudPalette.blush.opacity(0.65)) }
            pen.oval(0.5, 0.49, 0.145, 0.105, Self.cream)
            let ink = CloudPalette.eye
            if mood == .happy {
                pen.oval(0.5, 0.575, 0.045, 0.05, Color(hex: 0xF58CA0))
                pen.oval(0.5, 0.525, 0.07, 0.03, Self.cream)
            }
            pen.curve((0.5, 0.49), (0.49, 0.545), (0.435, 0.53), 0.016, ink)
            pen.curve((0.5, 0.49), (0.51, 0.545), (0.565, 0.53), 0.016, ink)
            pen.oval(0.5, 0.45, 0.05, 0.035, ink)
            pen.oval(0.485, 0.438, 0.014, 0.009, .white.opacity(0.8))
            for x in [0.355, 0.645] as [CGFloat] {
                if spa {
                    CloudProps.cucumber(pen, x, 0.375, 0.075)
                } else if mood == .asleep {
                    pen.curve((x - 0.05, 0.375), (x, 0.42), (x + 0.05, 0.375), 0.018, ink)
                } else {
                    pen.oval(x, 0.375, 0.045, 0.06, ink)
                    pen.oval(x + 0.012, 0.352, 0.019, 0.019, .white)
                    pen.oval(x - 0.014, 0.402, 0.009, 0.009, .white.opacity(0.8))
                }
            }
            // Collar with a tag.
            if !spa {
                pen.curve((0.31, 0.655), (0.5, 0.735), (0.69, 0.655), 0.045, Color(hex: 0xF08CAB))
                pen.heart(0.5, 0.735, 0.032, Color(hex: 0xFFC94D))
            } else {
                pen.curve((0.28, 0.655), (0.5, 0.75), (0.72, 0.655), 0.085, .white)
                pen.curve((0.28, 0.675), (0.5, 0.775), (0.72, 0.675), 0.014, Color(hex: 0xF7B7CB))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Things the cloud holds, eats, wears and plays with.
enum CloudProps {
    static func cucumber(_ pen: Pen, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        pen.oval(x, y, r, r, Color(hex: 0x6FA24C))
        pen.oval(x, y, r * 0.84, r * 0.84, Color(hex: 0xD9EFB4))
        pen.oval(x, y, r * 0.5, r * 0.5, Color(hex: 0xC4E296))
        for i in 0..<6 {
            let angle = Double(i) / 6 * 2 * .pi
            pen.oval(x + cos(angle) * r * 0.42, y + sin(angle) * r * 0.42, r * 0.1, r * 0.1, Color(hex: 0xF6FBE4))
        }
    }

    static func pancakes(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        pen.oval(x, y + 0.012, 0.17, 0.035, Color(hex: 0xE9E4F5))
        pen.oval(x, y, 0.17, 0.035, .white)
        for i in 0..<3 {
            let top = y - 0.015 - CGFloat(i) * 0.032
            pen.oval(x, top, 0.12, 0.032, Color(hex: 0xC98643))
            pen.oval(x, top - 0.010, 0.12, 0.028, Color(hex: 0xF0BC72))
        }
        // Syrup running over the edge, then butter and a strawberry.
        pen.oval(x, y - 0.090, 0.088, 0.018, Color(hex: 0xB5651D))
        for (dx, drop) in [(-0.07, 0.05), (0.02, 0.065), (0.075, 0.035)] as [(CGFloat, CGFloat)] {
            pen.line([(x + dx, y - 0.085), (x + dx, y - 0.085 + drop)], 0.026, Color(hex: 0xB5651D))
        }
        pen.box(x - 0.015, y - 0.102, 0.03, 0.015, corner: 0.006, Color(hex: 0xFFF0A8), to: Color(hex: 0xFFDF70))
        pen.heart(x + 0.05, y - 0.112, 0.022, Color(hex: 0xF0506E))
    }

    static func ramen(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        pen.steam(x - 0.05, y - 0.10)
        pen.steam(x + 0.05, y - 0.115)
        pen.line([(x + 0.06, y - 0.06), (x + 0.20, y - 0.16)], 0.014, Color(hex: 0xA65A3A))
        pen.line([(x + 0.08, y - 0.05), (x + 0.215, y - 0.135)], 0.014, Color(hex: 0xA65A3A))
        var bowl = Path()
        bowl.move(to: pen.point(x - 0.15, y - 0.06))
        bowl.addQuadCurve(to: pen.point(x + 0.15, y - 0.06), control: pen.point(x, y + 0.17))
        bowl.closeSubpath()
        pen.context.fill(bowl, with: .linearGradient(Gradient(colors: [Color(hex: 0xF58CA9), Color(hex: 0xE4648B)]), startPoint: pen.point(x, y - 0.06), endPoint: pen.point(x, y + 0.06)))
        pen.oval(x, y - 0.06, 0.15, 0.035, Color(hex: 0xFFD5E0))
        pen.oval(x, y - 0.058, 0.132, 0.027, Color(hex: 0xF2B45C))
        for i in 0..<4 {
            let dx = CGFloat(i) * 0.032 - 0.085
            pen.curve((x + dx, y - 0.052), (x + dx + 0.025, y - 0.085), (x + dx + 0.05, y - 0.052), 0.011, Color(hex: 0xFFEBB5))
        }
        pen.oval(x + 0.07, y - 0.066, 0.034, 0.02, .white)
        pen.oval(x + 0.07, y - 0.067, 0.016, 0.011, Color(hex: 0xFFB020))
    }

    /// The pup's dinner, with a bone on it.
    static func dish(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        for (dx, dy) in [(-0.05, -0.052), (0.0, -0.062), (0.05, -0.052)] as [(CGFloat, CGFloat)] { pen.oval(x + dx, y + dy, 0.03, 0.02, Color(hex: 0xA8734A)) }
        pen.shape([(x - 0.085, y - 0.045), (x + 0.085, y - 0.045), (x + 0.11, y + 0.02), (x - 0.11, y + 0.02)], Color(hex: 0x8FC7DC))
        pen.line([(x - 0.085, y - 0.045), (x + 0.085, y - 0.045)], 0.016, Color(hex: 0xB9E2F0))
        pen.line([(x - 0.025, y - 0.01), (x + 0.025, y - 0.01)], 0.013, .white)
        for dx in [-0.032, 0.032] as [CGFloat] { for dy in [-0.007, 0.007] as [CGFloat] { pen.oval(x + dx, y - 0.01 + dy, 0.0095, 0.0095, .white) } }
    }

    static func watermelon(_ pen: Pen, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        func half(_ r: CGFloat, _ color: Color) {
            var path = Path()
            path.addArc(center: pen.point(x, y), radius: r * pen.side, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            path.closeSubpath()
            pen.context.fill(path, with: .color(color))
        }
        half(r, Color(hex: 0x5FA35A)); half(r * 0.88, Color(hex: 0xEAF5D0)); half(r * 0.78, Color(hex: 0xFF6B7F))
        for (dx, dy) in [(-0.45, 0.2), (-0.12, 0.28), (0.2, 0.2), (0.48, 0.18), (0.05, 0.55)] as [(CGFloat, CGFloat)] {
            pen.oval(x + dx * r, y + dy * r, r * 0.045, r * 0.07, Color(hex: 0x3B2340))
        }
    }

    static func mug(_ pen: Pen, _ x: CGFloat, _ y: CGFloat, _ color: Color = Color(hex: 0xF58CA9), filling: Color = Color(hex: 0xB9793F)) {
        pen.steam(x, y - 0.085)
        var handle = Path()
        handle.addEllipse(in: pen.rect(x + 0.075, y, 0.032, 0.034))
        pen.context.stroke(handle, with: .color(color), lineWidth: 0.017 * pen.side)
        pen.box(x, y, 0.072, 0.068, corner: 0.026, color, to: color.opacity(0.92))
        pen.oval(x, y - 0.062, 0.072, 0.018, .white)
        pen.oval(x, y - 0.061, 0.060, 0.013, filling)
    }

    static func controller(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        let body = Color(hex: 0xB79BF5), deep = Color(hex: 0x8F70DC)
        for dx in [-0.095, 0.095] as [CGFloat] { pen.oval(x + dx, y + 0.028, 0.052, 0.062, body, to: deep) }
        pen.box(x, y, 0.125, 0.05, corner: 0.045, body, to: deep)
        pen.line([(x - 0.085, y - 0.005), (x - 0.045, y - 0.005)], 0.015, .white)
        pen.line([(x - 0.065, y - 0.025), (x - 0.065, y + 0.015)], 0.015, .white)
        for (dx, dy, c) in [(0.045, -0.005, 0xFF7FA8), (0.085, -0.005, 0x8FE0D4), (0.065, -0.026, 0xFFD166), (0.065, 0.016, 0xFFFFFF)] as [(CGFloat, CGFloat, UInt32)] {
            pen.oval(x + dx, y + dy, 0.0115, 0.0115, Color(hex: c))
        }
    }

    static func ukulele(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        pen.turned(-28, about: x, y) { pen in
            pen.box(x + 0.19, y, 0.14, 0.02, corner: 0.008, Color(hex: 0x8A5A3A))
            pen.box(x + 0.345, y, 0.034, 0.03, corner: 0.012, Color(hex: 0x6E4529))
            for (dx, dy) in [(0.33, -0.036), (0.36, -0.036), (0.33, 0.036), (0.36, 0.036)] as [(CGFloat, CGFloat)] { pen.oval(x + dx, y + dy, 0.009, 0.009, Color(hex: 0xFFE3A6)) }
            pen.oval(x - 0.075, y, 0.105, 0.098, Color(hex: 0xF3B765), to: Color(hex: 0xD98F3E))
            pen.oval(x + 0.04, y, 0.078, 0.074, Color(hex: 0xF3B765), to: Color(hex: 0xDC9444))
            pen.oval(x + 0.005, y, 0.034, 0.034, Color(hex: 0x6E4529))
            pen.box(x - 0.105, y, 0.011, 0.036, corner: 0.004, Color(hex: 0x6E4529))
            for dy in [-0.011, -0.004, 0.004, 0.011] as [CGFloat] { pen.line([(x - 0.105, y + dy), (x + 0.32, y + dy)], 0.003, .white.opacity(0.9)) }
        }
    }

    static func book(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        pen.shape([(x - 0.15, y - 0.065), (x, y - 0.045), (x + 0.15, y - 0.065), (x + 0.15, y + 0.06), (x, y + 0.08), (x - 0.15, y + 0.06)], Color(hex: 0xF08CAB))
        pen.shape([(x - 0.135, y - 0.075), (x, y - 0.052), (x, y + 0.066), (x - 0.135, y + 0.045)], .white)
        pen.shape([(x + 0.135, y - 0.075), (x, y - 0.052), (x, y + 0.066), (x + 0.135, y + 0.045)], Color(hex: 0xFFF6EE))
        for i in 0..<3 { let dy = CGFloat(i) * 0.026; pen.line([(x - 0.11, y - 0.038 + dy), (x - 0.03, y - 0.025 + dy)], 0.007, Color(hex: 0xC9BBD9)) }
    }

    /// Seen from behind, with a heart on the lid.
    static func laptop(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        pen.box(x, y - 0.075, 0.15, 0.085, corner: 0.02, Color(hex: 0xF3EEFB), to: Color(hex: 0xCFC4E8))
        pen.heart(x, y - 0.075, 0.026, Color(hex: 0xF58CA9))
        pen.box(x, y + 0.014, 0.175, 0.011, corner: 0.01, Color(hex: 0xB9ACD8))
    }

    static func tote(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        for (dx, turn) in [(-0.035, -9.0), (0.035, 8.0)] as [(CGFloat, Double)] {
            pen.turned(turn, about: x + dx, y - 0.08) {
                $0.box(x + dx, y - 0.09, 0.036, 0.055, corner: 0.016, .white, to: Color(hex: 0xF6E4F0))
                $0.heart(x + dx, y - 0.11, 0.014, Color(hex: 0xF58CA9))
            }
        }
        pen.curve((x - 0.06, y - 0.05), (x, y - 0.22), (x + 0.06, y - 0.05), 0.017, Color(hex: 0x9FB06B))
        pen.shape([(x - 0.11, y - 0.055), (x + 0.11, y - 0.055), (x + 0.095, y + 0.09), (x - 0.095, y + 0.09)], Color(hex: 0xC8D59A))
    }

    static func duck(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        pen.oval(x, y, 0.055, 0.035, Color(hex: 0xFFD84D), to: Color(hex: 0xFFBE2E))
        pen.oval(x + 0.03, y - 0.045, 0.033, 0.032, Color(hex: 0xFFE070))
        pen.oval(x + 0.066, y - 0.04, 0.017, 0.009, Color(hex: 0xFF8A3D))
        pen.oval(x + 0.037, y - 0.053, 0.006, 0.008, CloudPalette.eye)
    }

    static func bubble(_ pen: Pen, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        pen.oval(x, y, r, r, .white.opacity(0.35))
        pen.context.stroke(Path(ellipseIn: pen.rect(x, y, r, r)), with: .color(.white.opacity(0.9)), lineWidth: max(0.7, 0.005 * pen.side))
        pen.oval(x - r * 0.35, y - r * 0.4, r * 0.2, r * 0.16, .white)
    }

    static func note(_ pen: Pen, _ x: CGFloat, _ y: CGFloat, _ color: Color) {
        pen.oval(x, y, 0.019, 0.015, color)
        pen.line([(x + 0.016, y), (x + 0.016, y - 0.07)], 0.009, color)
        pen.curve((x + 0.016, y - 0.07), (x + 0.045, y - 0.06), (x + 0.04, y - 0.035), 0.009, color)
    }

    static func plant(_ pen: Pen, _ x: CGFloat, _ y: CGFloat) {
        for (dx, dy) in [(-0.05, -0.12), (0.0, -0.17), (0.05, -0.12)] as [(CGFloat, CGFloat)] {
            pen.curve((x, y - 0.03), (x + dx * 0.2, y + dy * 0.7), (x + dx, y + dy), 0.028, Color(hex: 0x8FA65B))
        }
        pen.shape([(x - 0.045, y - 0.04), (x + 0.045, y - 0.04), (x + 0.034, y + 0.04), (x - 0.034, y + 0.04)], Color(hex: 0xF2A9A0))
    }
}

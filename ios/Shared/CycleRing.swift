import SwiftUI
import UIKit

// The flowing ring and the light behind it, shared by the cycle page, home
// and the widget so they always match.

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Each phase's color, by its name in `CycleEngine.Phase`.
enum RingColors {
    static func flow(_ phase: String) -> Color {
        switch phase {
        case "period": Color(hex: 0xFF86B0)
        case "follicular": Color(hex: 0xA3E2DC)
        case "ovulation": Color(hex: 0xFFC97F)
        default: Color(hex: 0xC6ADFF)
        }
    }

    static func deep(_ phase: String) -> Color {
        switch phase {
        case "period": Color(hex: 0xFF6A9C)
        case "follicular": Color(hex: 0x74CFCB)
        case "ovulation": Color(hex: 0xFFAE5C)
        default: Color(hex: 0xAB8AFA)
        }
    }

    /// On hormonal birth control the phases don't apply: one soft pink.
    static let plain = [
        FlowRing.Arc(start: 0, end: 0.5, color: flow("period"), deep: flow("period")),
        FlowRing.Arc(start: 0.5, end: 1, color: Color(hex: 0xFFCFDD), deep: flow("period")),
    ]
}

/// The page: near-white, with soft pink light moving through it as if
/// someone's behind frosted glass. Gradients only (no blur), so it's cheap
/// and renders the same in a saved bouquet picture.
struct GlowBackdrop: View {
    private struct Light {
        let color: Color, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, opacity: Double
    }

    private static let lights: [Light] = [
        Light(color: Color(hex: 0xF58BB2), x: 0.50, y: 0.44, width: 1.30, height: 0.62, opacity: 0.62),
        Light(color: Color(hex: 0xF2709F), x: 0.16, y: 0.62, width: 0.95, height: 0.56, opacity: 0.42),
        Light(color: Color(hex: 0xC7A6F5), x: 0.98, y: 0.28, width: 0.95, height: 0.46, opacity: 0.44),
        Light(color: Color(hex: 0xFFC2A3), x: 0.92, y: 0.76, width: 1.00, height: 0.46, opacity: 0.50),
        Light(color: Color(hex: 0xF78DB4), x: 0.45, y: 1.04, width: 1.50, height: 0.46, opacity: 0.52),
    ]

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xFFF8FA)))
            for light in Self.lights {
                var layer = context
                layer.translateBy(x: light.x * size.width, y: light.y * size.height)
                layer.scaleBy(x: light.width * size.width / 2, y: light.height * size.height / 2)
                // Eased stops, so the light has no visible edge.
                let stops: [Gradient.Stop] = (0...5).map { step in
                    let at = Double(step) / 5
                    let fade: Double = (1 - at) * (1 - at) * (1 + 2 * at)
                    return Gradient.Stop(color: light.color.opacity(light.opacity * fade), location: at)
                }
                layer.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                           with: .radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: 1))
            }
        }
        .accessibilityHidden(true)
    }
}

/// The cycle as one true circle of color: each phase melts into the next,
/// and slow light travels round inside it. The edges never move. One phase
/// can be lifted out as a brighter, thicker arc.
struct FlowRing: View {
    struct Arc: Equatable {
        var start: Double
        var end: Double
        var color: Color
        var deep: Color
    }

    /// Where each color sits, as shares of the circle from the top.
    let colors: [Arc]
    var lifted: Arc?
    let diameter: CGFloat
    let line: CGFloat
    /// Widgets are pictures: no moving light.
    var still = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let paint = AngularGradient(gradient: Gradient(stops: stops), center: .center, angle: .degrees(-90))
        ZStack {
            // What it throws on the page.
            Circle().stroke(paint, lineWidth: line).blur(radius: diameter * 0.05).opacity(0.45)

            ZStack {
                Circle().stroke(paint, lineWidth: line)
                if !still { travellingLight }
                // Rounded like a tube: light along the middle, a bright rim.
                Circle().stroke(.white.opacity(0.35), lineWidth: line * 0.3).blur(radius: line * 0.16)
            }
            .mask { Circle().stroke(lineWidth: line) }
            .opacity(lifted == nil ? 1 : 0.8)
            Circle().stroke(.white.opacity(0.85), lineWidth: 1).padding(-line / 2)
            Circle().stroke(.white.opacity(0.85), lineWidth: 1).padding(line / 2)

            if let lifted {
                let band = ArcBand(start: lifted.start, end: lifted.end, width: line + 5)
                band.fill(lifted.deep).blur(radius: 9).opacity(0.45)
                band.fill(RadialGradient(colors: [lifted.color, lifted.deep], center: .center, startRadius: diameter / 2 - line * 0.2, endRadius: diameter / 2 + line * 1.5))
                band.stroke(.white, lineWidth: 1.5)
            }
        }
        .frame(width: diameter, height: diameter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Three soft patches of light going round at their own pace.
    private var travellingLight: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { time in
            let t = reduceMotion ? 0 : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 720)
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Ellipse()
                        .fill(.white.opacity([0.55, 0.4, 0.45][i]))
                        .frame(width: diameter * [0.34, 0.24, 0.28][i], height: line * 0.8)
                        .blur(radius: line * 0.36)
                        .offset(y: -diameter / 2)
                        .rotationEffect(.degrees(t * [10, -7, 5][i] + [20, 150, 265][i]))
                }
            }
        }
    }

    /// Each color holds in the middle of its stretch and melts at the ends.
    private var stops: [Gradient.Stop] {
        guard let first = colors.first, let last = colors.last, colors.count > 1 else {
            let only = colors.first?.color ?? .white
            return [.init(color: only, location: 0), .init(color: only, location: 1)]
        }
        let seam = Self.mix(first.color, last.color)
        var stops = [Gradient.Stop(color: seam, location: 0)]
        for (index, piece) in colors.enumerated() {
            // Blend through light: pink straight into aqua goes gray.
            if index > 0 { stops.append(.init(color: Self.mix(colors[index - 1].color, piece.color), location: piece.start)) }
            let melt = min(0.07, (piece.end - piece.start) * 0.45)
            stops.append(.init(color: piece.color, location: piece.start + melt))
            stops.append(.init(color: piece.color, location: piece.end - melt))
        }
        stops.append(.init(color: seam, location: 1))
        return stops
    }

    /// Halfway between two colors, and lighter.
    private static func mix(_ a: Color, _ b: Color) -> Color {
        var x = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0)), y = x
        UIColor(a).getRed(&x.0, green: &x.1, blue: &x.2, alpha: &x.3)
        UIColor(b).getRed(&y.0, green: &y.1, blue: &y.2, alpha: &y.3)
        let lift = { (a: CGFloat, b: CGFloat) -> Double in Double(a + b) / 2 * 0.6 + 0.4 }
        return Color(red: lift(x.0, y.0), green: lift(x.1, y.1), blue: lift(x.2, y.2))
    }
}

/// A piece of the ring with round ends, centered on the circle's edge. It
/// slides to its new place when the phase changes.
private struct ArcBand: Shape {
    var start: Double
    var end: Double
    let width: CGFloat

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(start, end) }
        set { start = newValue.first; end = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2
        // The round ends stick out, so start and stop that much sooner.
        let cap = min(Double(width / 2 / radius) / (2 * .pi), (end - start) / 2.01)
        var path = Path()
        path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: radius,
                    startAngle: .degrees((start + cap) * 360 - 90), endAngle: .degrees((end - cap) * 360 - 90), clockwise: false)
        return path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

/// A word bent along a circle, centered on `fraction` of the way round
/// from the top. Flips on the bottom half so it never reads upside down.
struct ArcText: View {
    let text: String
    let fraction: Double
    let radius: CGFloat
    /// The share of the circle it has to fit in.
    let room: Double
    var size: CGFloat = 13
    var bold = false

    var body: some View {
        Canvas { context, canvas in
            let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            func resolve(_ size: CGFloat) -> [(GraphicsContext.ResolvedText, CGFloat)] {
                text.map {
                    let glyph = context.resolve(Text(String($0)).font(.custom(bold ? "HelveticaNeue-Medium" : "HelveticaNeue", fixedSize: size)).foregroundColor(CloudPalette.ink))
                    return (glyph, glyph.measure(in: canvas).width)
                }
            }
            let available = room * 2 * .pi * radius - 10
            var glyphs = resolve(size)
            var width = glyphs.reduce(0) { $0 + $1.1 }
            if width > available {
                glyphs = resolve(size * available / width)
                width = glyphs.reduce(0) { $0 + $1.1 }
            }
            let flipped = fraction > 0.25 && fraction < 0.75
            var along = -width / 2
            for (glyph, advance) in glyphs {
                let turn = fraction * 2 * .pi + (flipped ? -1 : 1) * (along + advance / 2) / radius
                context.drawLayer { layer in
                    layer.translateBy(x: center.x + sin(turn) * radius, y: center.y - cos(turn) * radius)
                    layer.rotate(by: .radians(turn + (flipped ? .pi : 0)))
                    layer.draw(glyph, at: .zero)
                }
                along += advance
            }
        }
        .allowsHitTesting(false)
    }
}

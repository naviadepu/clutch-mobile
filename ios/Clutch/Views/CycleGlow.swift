import SwiftUI
import UIKit

// The look of the "your cycle" page: blush light, panes of glass, spheres
// of color, and the flowing ring. Only that page (and the ring wherever
// the cycle wheel appears) uses these.

extension Color {
    /// The cycle page's accent. White text reads on it.
    static let rose = Color(hex: 0xD42E6C)
}

extension CycleEngine.Phase {
    /// The phase's light, in the ring and on its tile.
    var palette: GlowPalette {
        switch self {
        case .period: .rose
        case .follicular: .aqua
        case .ovulation: .amber
        case .luteal: .violet
        }
    }

    /// Where its lifted arc deepens, toward the outer edge.
    var flowDeep: Color { RingColors.deep(rawValue) }

    /// Its color in the ring; dark text reads on it.
    var flow: Color { RingColors.flow(rawValue) }
}

// MARK: - Glass

private let iridescence = AngularGradient(
    colors: [
        .white, Color(hex: 0xFFD3E4).opacity(0.9), Color(hex: 0xCDB8FF).opacity(0.75), Color(hex: 0xB9ECF5).opacity(0.7),
        .white.opacity(0.9), Color(hex: 0xFFDDB8).opacity(0.75), Color(hex: 0xFFB5D0).opacity(0.8), .white,
    ],
    center: .center, angle: .degrees(-60)
)

private struct Glass<S: InsettableShape>: ViewModifier {
    let shape: S
    let milk: Double
    let lifted: Bool

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    // Enough frost to soften what's behind, not so much that
                    // the pane turns to paper.
                    shape.fill(.ultraThinMaterial).opacity(min(milk * milk * 2, 1))
                    shape.fill(LinearGradient(colors: [.white.opacity(min(milk + 0.16, 1)), .white.opacity(milk * 0.8)], startPoint: .top, endPoint: .bottom))
                    // Thick glass is brightest just inside its edge.
                    shape.strokeBorder(.white.opacity(0.8), lineWidth: 6).blur(radius: 6)
                    shape.strokeBorder(.white.opacity(0.9), lineWidth: 1.4)
                    shape.strokeBorder(iridescence, lineWidth: 1.4).opacity(0.65)
                }
                .clipShape(shape)
                .environment(\.colorScheme, .light)
                .shadow(color: Color(hex: 0xC2386F).opacity(lifted ? 0.16 : 0), radius: lifted ? 18 : 0, y: lifted ? 9 : 0)
                .allowsHitTesting(false)
            }
            .contentShape(shape)
    }
}

extension View {
    /// A pane of glass behind this view. `milk` is how much white is in it:
    /// more behind long text, less on small controls.
    func glass<S: InsettableShape>(_ shape: S, milk: Double = 0.42, lifted: Bool = true) -> some View {
        modifier(Glass(shape: shape, milk: milk, lifted: lifted))
    }

    /// The filled rose button.
    func roseGlow<S: InsettableShape>(_ shape: S) -> some View {
        background {
            shape
                .fill(LinearGradient(colors: [Color(hex: 0xE8548A), .rose], startPoint: .top, endPoint: .bottom))
                .overlay { shape.strokeBorder(.white.opacity(0.55), lineWidth: 1) }
                .shadow(color: Color.rose.opacity(0.32), radius: 14, y: 7)
        }
        .contentShape(shape)
    }
}

// MARK: - Spheres

/// The colors in one sphere.
struct GlowPalette: Equatable {
    /// The main color, the shade it falls into, the light folded across
    /// it, and the glow around its far edge.
    let body: Color, deep: Color, light: Color, edge: Color

    static let rose = GlowPalette(body: Color(hex: 0xFF5C93), deep: Color(hex: 0xE0347A), light: Color(hex: 0xFFD0C6), edge: Color(hex: 0xFF9AD0))
    static let aqua = GlowPalette(body: Color(hex: 0x8FDCD6), deep: Color(hex: 0x4FA9C9), light: Color(hex: 0xFFE3EE), edge: Color(hex: 0xFFB0D2))
    static let amber = GlowPalette(body: Color(hex: 0xFFB765), deep: Color(hex: 0xFF7A78), light: Color(hex: 0xFFF2BF), edge: Color(hex: 0xFF9FC4))
    static let violet = GlowPalette(body: Color(hex: 0xB08CFA), deep: Color(hex: 0x6E56D6), light: Color(hex: 0xF6D4FF), edge: Color(hex: 0xFF9FD2))
    static let dusk = GlowPalette(body: Color(hex: 0x8C83C9), deep: Color(hex: 0x4B3F86), light: Color(hex: 0xE9BFDD), edge: Color(hex: 0xB59BF2))
    static let pearl = GlowPalette(body: Color(hex: 0xFFB3CD), deep: Color(hex: 0xF07AA8), light: Color(hex: 0xFFFFFF), edge: Color(hex: 0xCDB4FF))
}

/// A sphere of light: a soft body with one fold of light across it, a
/// bright rim, and color bleeding into the page around it.
struct GlowOrb: View {
    var palette: GlowPalette = .rose
    /// The light inside turns slowly.
    var moves = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height) * 0.74
            ZStack {
                Circle().fill(palette.edge).frame(width: d, height: d).blur(radius: d * 0.15).offset(x: d * 0.07, y: -d * 0.06).opacity(0.75)
                Circle().fill(palette.body).frame(width: d, height: d).blur(radius: d * 0.17).offset(x: -d * 0.06, y: d * 0.10).opacity(0.7)
                if moves && !reduceMotion {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { time in
                        sphere(d, turn: time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 40) / 40 * 360)
                    }
                } else {
                    sphere(d, turn: 0)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func sphere(_ d: CGFloat, turn: Double) -> some View {
        ZStack {
            LinearGradient(colors: [palette.body, palette.deep], startPoint: .topTrailing, endPoint: .bottomLeading)
            // The fold: light on one side of a soft diagonal, shade on the other.
            Ellipse()
                .fill(LinearGradient(colors: [palette.light, palette.light.opacity(0.25)], startPoint: .bottomTrailing, endPoint: .topLeading))
                .frame(width: d * 1.15, height: d * 0.62)
                .blur(radius: d * 0.055)
                .rotationEffect(.degrees(-38))
                .offset(x: d * 0.24, y: d * 0.26)
            Ellipse()
                .fill(palette.edge.opacity(0.75))
                .frame(width: d * 0.8, height: d * 0.36)
                .blur(radius: d * 0.10)
                .rotationEffect(.degrees(-38))
                .offset(x: -d * 0.22, y: -d * 0.3)
        }
        .frame(width: d, height: d)
        .rotationEffect(.degrees(turn))
        .overlay {
            Circle().strokeBorder(palette.light.opacity(0.9), lineWidth: d * 0.07).blur(radius: d * 0.045)
        }
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(.white.opacity(0.65), lineWidth: max(0.6, d * 0.006)) }
    }
}

/// An icon on a small glass disc with colored light in it. Picked, the
/// light comes fully on and the icon turns white.
struct GlowDisc: View {
    let symbol: String
    var palette: GlowPalette = .rose
    var on = false
    var size: CGFloat = 58
    /// The cloud making this face, instead of the symbol.
    var cloud: FuzzyCloud.Face?
    /// A cut-out photo, instead of the symbol.
    var photo: String?

    var body: some View {
        ZStack {
            Circle().fill(.white.opacity(on ? 0 : 0.62))
            Group {
                if on { Circle().fill(LinearGradient(colors: [palette.body, palette.deep], startPoint: .topTrailing, endPoint: .bottomLeading)) }
                Circle().fill(palette.body).frame(width: size * 0.7).blur(radius: size * 0.16).offset(x: -size * 0.22, y: size * 0.24).opacity(on ? 0.9 : 0.5)
                Circle().fill(palette.edge).frame(width: size * 0.6).blur(radius: size * 0.16).offset(x: size * 0.26, y: -size * 0.2).opacity(on ? 0.7 : 0.55)
            }
            Circle().strokeBorder(.white.opacity(0.9), lineWidth: size * 0.07).blur(radius: size * 0.045)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(.white.opacity(0.95), lineWidth: 1) }
        .overlay {
            Group {
                if let cloud {
                    // A little wider than the disc, so its face stays readable.
                    FuzzyCloud(face: cloud, paws: false).frame(width: size * 1.16).fixedSize()
                } else if let photo {
                    Image(photo).resizable().scaledToFit().frame(height: size * 0.82)
                } else {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.35, weight: on ? .medium : .light))
                        .foregroundStyle(on ? Color.white : Color.cardInk)
                }
            }
                .shadow(color: on ? palette.deep.opacity(0.9) : .clear, radius: 3)
        }
        .shadow(color: palette.deep.opacity(on ? 0.42 : 0.14), radius: on ? 12 : 8, y: on ? 5 : 4)
    }
}

// MARK: - The ring

/// The cycle page's type: one clean, light family.
enum CycleType {
    static func title(_ size: CGFloat) -> Font { .custom("HelveticaNeue-Light", size: size, relativeTo: .largeTitle) }
    static func text(_ size: CGFloat) -> Font { .custom("HelveticaNeue", size: size, relativeTo: .subheadline) }
    static func strong(_ size: CGFloat) -> Font { .custom("HelveticaNeue-Medium", size: size, relativeTo: .subheadline) }
}

/// A pane of glass holding one section of the cycle page.
struct GlassPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass(RoundedRectangle(cornerRadius: 30, style: .continuous), milk: 0.46)
    }
}

import SwiftUI
import UIKit

// What each phase means, in pictures: a colored tile per phase (the same
// color as its piece of the ring) that opens a short page about it.

extension CycleEngine.Phase {
    /// The name on the ring and the tiles.
    var shortName: String {
        switch self {
        case .period: "Menstrual"
        case .follicular: "Follicular"
        case .ovulation: "Ovulation"
        case .luteal: "Luteal"
        }
    }

    /// What the body's doing, in two words.
    var gist: String {
        switch self {
        case .period: "you bleed"
        case .follicular: "egg grows"
        case .ovulation: "egg releases"
        case .luteal: "body waits"
        }
    }

    var cloud: FuzzyCloud.Face {
        switch self {
        case .period: .cozy
        case .follicular: .sprouting
        case .ovulation: .glowing
        case .luteal: .mellow
        }
    }

    struct Fact: Identifiable {
        let symbol: String
        let label: String
        let text: String
        var id: String { label }
    }

    /// General, never a claim about her.
    var facts: [Fact] {
        switch self {
        case .period: [
            Fact(symbol: "drop.fill", label: "Body", text: "The lining of your uterus sheds"),
            Fact(symbol: "face.smiling", label: "Might feel", text: "Crampy or tired"),
            Fact(symbol: "flame.fill", label: "Can help", text: "Warmth and rest"),
        ]
        case .follicular: [
            Fact(symbol: "leaf.fill", label: "Body", text: "Estrogen climbs as an egg gets ready"),
            Fact(symbol: "face.smiling", label: "Might feel", text: "More energy"),
            Fact(symbol: "figure.walk", label: "Can help", text: "Moving in a way you like"),
        ]
        case .ovulation: [
            Fact(symbol: "sparkles", label: "Body", text: "An ovary lets go of an egg"),
            Fact(symbol: "face.smiling", label: "Might feel", text: "A twinge on one side, or nothing"),
            Fact(symbol: "calendar", label: "Good to know", text: "The day is a guess and can shift"),
        ]
        case .luteal: [
            Fact(symbol: "moon.fill", label: "Body", text: "Progesterone rises, then drops"),
            Fact(symbol: "face.smiling", label: "Might feel", text: "PMS, cravings or low mood"),
            Fact(symbol: "bed.double.fill", label: "Can help", text: "Sleep and slower days"),
        ]
        }
    }
}

/// The four phases in ring order. Tap one to learn about it.
struct PhaseTiles: View {
    let engine: CycleEngine
    var current: CycleEngine.Phase?

    @State private var open: CycleEngine.Phase?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Hormonal birth control changes or stops these phases.
        if !engine.usesHormonalBirthControl {
            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 4)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(CycleEngine.Phase.allCases, id: \.self) { phase in
                    Button { open = phase } label: { tile(phase) }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("\(phase.shortName): \(phase.gist)" + (phase == current ? ", you're here" : ""))
                        .accessibilityHint("Learn more")
                }
            }
            .sheet(item: $open) { PhaseSheet(engine: engine, phase: $0) }
        }
    }

    private func tile(_ phase: CycleEngine.Phase) -> some View {
        let here = phase == current
        return VStack(spacing: 3) {
            FuzzyCloud(face: phase.cloud).frame(width: 58)
            Text(phase.shortName)
                .font(.custom("InterTight-SemiBold", size: 14, relativeTo: .footnote))
            Text(phase.gist)
                .font(.custom("DMSans-Regular", size: 11, relativeTo: .caption))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(Color.cardInk)
        .padding(.horizontal, 5)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(phase.tint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            if here { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.cardInk, lineWidth: 2) }
        }
        .contentShape(Rectangle())
    }
}

/// The cycle page's phases. Tap one and the ring above lights it up, with
/// what it is in one line and more behind "Learn more". It stays lit until
/// she taps another phase, or the cloud to go back to today.
struct PhasePicker: View {
    let engine: CycleEngine
    let today: CycleEngine.Phase?
    @Binding var picked: CycleEngine.Phase?

    @State private var reading: CycleEngine.Phase?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var shown: CycleEngine.Phase? { picked ?? today }

    var body: some View {
        // Hormonal birth control changes or stops these phases.
        if !engine.usesHormonalBirthControl {
            VStack(spacing: 10) {
                let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 4)
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(CycleEngine.Phase.allCases) { phase in
                        Button { pick(phase) } label: { tile(phase) }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .ignore)
                            .accessibilityAddTraits(phase == shown ? [.isButton, .isSelected] : .isButton)
                            .accessibilityLabel("\(phase.shortName): \(phase.gist)" + (phase == today ? ", you're here" : ""))
                            .accessibilityHint("Shows it on the ring")
                    }
                }
                if let shown { about(shown) }
            }
            .sheet(item: $reading) { PhaseSheet(engine: engine, phase: $0) }
        }
    }

    private func pick(_ phase: CycleEngine.Phase) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            picked = phase == today ? nil : phase
        }
    }

    private func tile(_ phase: CycleEngine.Phase) -> some View {
        let on = phase == shown
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return VStack(spacing: 6) {
            GlowOrb(palette: phase.palette).frame(width: 56, height: 56)
            Text(phase.shortName)
                .font(on ? CycleType.strong(14) : CycleType.text(14))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(Color.cardInk)
        .padding(.horizontal, 4)
        .padding(.top, 8)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity)
        .glass(shape, milk: on ? 0.7 : 0.3, lifted: on)
        .overlay { if on { shape.strokeBorder(phase.flowDeep, lineWidth: 2) } }
    }

    private func about(_ phase: CycleEngine.Phase) -> some View {
        Button { reading = phase } label: {
            HStack(spacing: 12) {
                Text(phase.facts.first?.text ?? phase.gist)
                    .font(CycleType.text(15))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Text("Learn more").font(CycleType.strong(14))
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(Color.rose)
                .fixedSize()
            }
            .foregroundStyle(Color.cardInk)
            // Room for two lines, so nothing below jumps between phases.
            .frame(minHeight: 38)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glass(RoundedRectangle(cornerRadius: 22, style: .continuous), milk: 0.42, lifted: false)
        }
        .buttonStyle(.plain)
    }
}

extension CycleEngine.Phase: Identifiable {
    var id: Self { self }
}

/// One phase: the cloud, its stretch of the hormone curve, three facts.
/// Swipe, or tap a color, for the others.
struct PhaseSheet: View {
    let engine: CycleEngine
    @State var phase: CycleEngine.Phase

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ForEach(CycleEngine.Phase.allCases) { other in
                    Button { withAnimation { phase = other } } label: {
                        Capsule()
                            .fill(other.tint)
                            .overlay(Capsule().strokeBorder(Color.cardInk, lineWidth: other == phase ? 2 : 0))
                            .frame(width: other == phase ? 44 : 28, height: 16)
                            .padding(.vertical, 14)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(other.shortName)
                    .accessibilityAddTraits(other == phase ? .isSelected : [])
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Color.cardInk)
                        .frame(width: 44, height: 44)
                        .background(Color.white.opacity(0.6), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)

            TabView(selection: $phase) {
                ForEach(CycleEngine.Phase.allCases) { page($0).tag($0) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .background {
            LinearGradient(colors: [phase.tint, Color.cream], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.3), value: phase)
        }
        .presentationDetents([.large])
    }

    private func page(_ phase: CycleEngine.Phase) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                FuzzyCloud(face: phase.cloud).frame(width: 150)
                VStack(spacing: 2) {
                    Text(phase.shortName)
                        .font(.custom("InterTight-SemiBold", size: 32, relativeTo: .largeTitle))
                        .tracking(-1)
                        .accessibilityAddTraits(.isHeader)
                    if let days = days(phase) {
                        Text(days).font(.custom("DMSans-Regular", size: 15, relativeTo: .subheadline))
                    }
                }
                HormoneCurve(highlighted: phase)
                VStack(spacing: 10) {
                    ForEach(phase.facts) { fact in
                        HStack(spacing: 14) {
                            Image(systemName: fact.symbol)
                                .font(.system(size: 18))
                                .frame(width: 46, height: 46)
                                .background(phase.tint, in: Circle())
                            VStack(alignment: .leading, spacing: 1) {
                                Text(fact.label).font(.custom("DMSans-Regular", size: 12, relativeTo: .caption)).opacity(0.75)
                                Text(fact.text).font(.custom("DMSans-Regular", size: 16, relativeTo: .body))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(Color.white.opacity(0.65), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
                EstimateNote()
                    .font(.custom("DMSans-Light", size: 12, relativeTo: .caption))
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Color.cardInk)
            .padding(.horizontal, 22)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
    }

    /// Her own days, only when they can be estimated.
    private func days(_ phase: CycleEngine.Phase) -> String? {
        guard engine.phaseBlocker == nil, let span = engine.phaseSpans.first(where: { $0.phase == phase }) else { return nil }
        return span.firstDay == span.lastDay
            ? "Around your day \(span.firstDay)"
            : "Around your days \(span.firstDay)\u{2013}\(span.lastDay)"
    }
}

/// The textbook rise and fall of estrogen and progesterone over the four
/// phase colors. An illustration of the order, not her levels.
struct HormoneCurve: View {
    let highlighted: CycleEngine.Phase

    private static let ends: [(CycleEngine.Phase, CGFloat)] = [(.period, 0.18), (.follicular, 0.44), (.ovulation, 0.57), (.luteal, 1)]
    private static let estrogen: [CGPoint] = [
        CGPoint(x: 0, y: 0.15), CGPoint(x: 0.18, y: 0.22), CGPoint(x: 0.34, y: 0.5), CGPoint(x: 0.45, y: 0.92),
        CGPoint(x: 0.56, y: 0.45), CGPoint(x: 0.75, y: 0.62), CGPoint(x: 0.9, y: 0.35), CGPoint(x: 1, y: 0.15),
    ]
    private static let progesterone: [CGPoint] = [
        CGPoint(x: 0, y: 0.07), CGPoint(x: 0.25, y: 0.07), CGPoint(x: 0.47, y: 0.1), CGPoint(x: 0.6, y: 0.42),
        CGPoint(x: 0.76, y: 0.88), CGPoint(x: 0.9, y: 0.45), CGPoint(x: 1, y: 0.08),
    ]
    private let estrogenColor = Color(hex: 0xB84A75)
    private let progesteroneColor = Color(hex: 0x6A4FA3)

    var body: some View {
        VStack(spacing: 8) {
            Canvas { context, size in
                var start: CGFloat = 0
                for (phase, end) in Self.ends {
                    let band = CGRect(x: start * size.width, y: 0, width: (end - start) * size.width - 2, height: size.height)
                    context.fill(Path(roundedRect: band, cornerRadius: 10), with: .color(phase.tint.opacity(phase == highlighted ? 1 : 0.3)))
                    start = end
                }
                let line = StrokeStyle(lineWidth: 3, lineCap: .round)
                context.stroke(Self.smooth(Self.estrogen, in: size), with: .color(estrogenColor), style: line)
                context.stroke(Self.smooth(Self.progesterone, in: size), with: .color(progesteroneColor), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 6]))
            }
            .frame(height: 96)
            HStack(spacing: 18) {
                key("Estrogen", estrogenColor, dash: [])
                key("Progesterone", progesteroneColor, dash: [1, 6])
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.65), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Typical hormones: estrogen peaks just before ovulation, progesterone peaks in the luteal phase")
    }

    private func key(_ name: String, _ color: Color, dash: [CGFloat]) -> some View {
        HStack(spacing: 6) {
            Path { $0.move(to: CGPoint(x: 2, y: 4)); $0.addLine(to: CGPoint(x: 22, y: 4)) }
                .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: dash))
                .frame(width: 24, height: 8)
            Text(name).font(.custom("DMSans-Regular", size: 12, relativeTo: .caption)).foregroundStyle(Color.cardInk)
        }
    }

    /// Catmull-Rom through the points, so the curve has no corners.
    private static func smooth(_ points: [CGPoint], in size: CGSize) -> Path {
        let p = points.map { CGPoint(x: $0.x * size.width, y: size.height * (1 - $0.y)) }
        var path = Path()
        path.move(to: p[0])
        for i in 0..<(p.count - 1) {
            let a = p[max(i - 1, 0)], b = p[i], c = p[i + 1], d = p[min(i + 2, p.count - 1)]
            path.addCurve(to: c,
                          control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                          control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
        }
        return path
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
                    let glyph = context.resolve(Text(String($0)).font(.custom(bold ? "HelveticaNeue-Medium" : "HelveticaNeue", fixedSize: size)).foregroundColor(Color.cardInk))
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

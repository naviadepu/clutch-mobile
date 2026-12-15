import SwiftUI
import WidgetKit

/// How to put the cloud on the Home Screen, acted out on a little phone:
/// hold, tap Edit, Add Widget, find Clutch, and there she is.
struct WidgetTutorialView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0

    private struct Step { let text: String }

    private static var steps: [Step] {
        let edit: Step
        if #available(iOS 18, *) {
            edit = Step(text: "Tap Edit, then Add Widget")
        } else {
            edit = Step(text: "Tap + in the corner")
        }
        return [
            Step(text: "Press and hold an empty spot on your Home Screen"),
            edit,
            Step(text: "Search for Clutch"),
            Step(text: "Pick a size and tap Add Widget"),
        ]
    }

    var body: some View {
        VStack(spacing: 22) {
            Text("Keep your cloud close")
                .font(CycleType.title(28))
                .padding(.top, 30)
            TutorialPhone(step: step)
                .frame(width: 210, height: 400)
                .accessibilityHidden(true)
            Text(Self.steps[step].text)
                .font(CycleType.text(17))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            .frame(height: 50)
            .padding(.horizontal, 32)
            .id(step)
            .transition(.opacity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Step \(step + 1) of \(Self.steps.count): \(Self.steps[step].text)")
            HStack(spacing: 7) {
                ForEach(Self.steps.indices, id: \.self) { i in
                    Button { go(to: i) } label: {
                        Capsule().fill(i == step ? Color.rose : Color.rose.opacity(0.25)).frame(width: i == step ? 22 : 8, height: 8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Step \(i + 1)")
                }
            }
            Spacer(minLength: 0)
            buttons
                .padding(.horizontal, 28)
                .padding(.bottom, 16)
        }
        .foregroundStyle(Color.cardInk)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(GlowBackdrop().ignoresSafeArea())
    }

    private var isLast: Bool { step == Self.steps.count - 1 }

    /// Back and Next, in glass; the last step ends it.
    private var buttons: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button { go(to: step - 1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .medium))
                        .frame(width: 54, height: 54)
                        .glass(Circle())
                }
                .accessibilityLabel("Back")
                .transition(.opacity)
            }
            Button {
                if isLast {
                    dismiss()
                } else {
                    go(to: step + 1)
                }
            } label: {
                Text(isLast ? "Got it" : "Next")
                    .font(CycleType.strong(17))
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .glass(Capsule())
            }
        }
        .buttonStyle(.plain)
    }

    private func go(to next: Int) {
        withAnimation(.easeInOut(duration: reduceMotion ? 0.2 : 0.45)) { step = next }
    }
}

/// A Home Screen in miniature, acting out each step: a long press sets the
/// apps jiggling, "Clutch" types itself into the search, and the cloud's
/// widget drops in with a bounce while the apps make room.
private struct TutorialPhone: View {
    let step: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var press = false
    @State private var jiggling = false
    /// Letters of "Clutch" typed into the search so far.
    @State private var typed = 0
    @State private var landed = false

    private static let name = "Clutch"

    private let apps: [(color: Color, symbol: String)] = [
        (0xFFB3C7, "heart.fill"), (0xA3E2DC, "message.fill"), (0xFFD79A, "sun.max.fill"), (0xC6ADFF, "music.note"),
        (0xB9C98A, "leaf.fill"), (0xFFC4A8, "camera.fill"), (0x9CC7F0, "envelope.fill"), (0xF5A9D0, "bag.fill"),
        (0xD7E3A0, "map.fill"), (0xBFD8F7, "book.fill"), (0xFFCF9C, "gamecontroller.fill"), (0xE2C6FF, "moon.fill"),
    ].map { (Color(hex: $0.0), $0.1) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 36, style: .continuous)
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0xC9DDF7), Color(hex: 0xF3D4E8)], startPoint: .top, endPoint: .bottom)
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || !(jiggling || landed))) { time in
                homeScreen(at: time.date.timeIntervalSinceReferenceDate)
            }
            .padding(.horizontal, 22)
            .padding(.top, 58)

            if step == 1 { editMenu.transition(.opacity) }
            if step == 2 { picker.transition(.move(edge: .bottom)) }

            // Her finger.
            Circle().fill(Color.cardInk.opacity(0.16))
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                .background {
                    // A ring spreads out from the touch.
                    Circle().strokeBorder(.white.opacity(0.9), lineWidth: 2)
                        .scaleEffect(press ? 2.3 : 1)
                        .opacity(press ? 0 : 0.8)
                }
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                .frame(width: 30, height: 30)
                .scaleEffect(press ? 0.75 : 1)
                .position(finger)
                .opacity(step == 3 ? 0 : 1)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.cardInk, lineWidth: 7))
        .overlay(alignment: .top) { Capsule().fill(Color.cardInk).frame(width: 64, height: 18).padding(.top, 12) }
        .shadow(color: Color(hex: 0xC2386F).opacity(0.18), radius: 22, y: 12)
        .task(id: step) { await act() }
    }

    // MARK: Parts

    private func homeScreen(at time: TimeInterval) -> some View {
        VStack(spacing: 14) {
            if landed {
                MascotSceneView(scene: .breakfast, hasFlower: false)
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
                    // Once she's in place, a little bounce to say hello.
                    .scaleEffect(reduceMotion ? 1 : 1 + 0.035 * sin(time * 3.2))
                    .rotationEffect(.degrees(jiggle(20, at: time) * 0.6))
                    .transition(reduceMotion ? .opacity : .scale(scale: 1.9).combined(with: .offset(x: 40, y: 190)).combined(with: .opacity))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 13), count: 4), spacing: 13) {
                ForEach(apps.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(apps[i].color)
                        .overlay { Image(systemName: apps[i].symbol).font(.system(size: 15)).foregroundStyle(.white.opacity(0.95)) }
                        .overlay(alignment: .topLeading) {
                            if jiggling {
                                Image(systemName: "minus").font(.system(size: 6, weight: .bold)).foregroundStyle(Color.cardInk)
                                    .frame(width: 12, height: 12)
                                    .background(Color.white.opacity(0.9), in: Circle())
                                    .offset(x: -4, y: -4)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .frame(width: 34, height: 34)
                        .rotationEffect(.degrees(jiggle(i, at: time)))
                        .offset(y: jiggle(i + 5, at: time) * 0.18)
                }
            }
        }
    }

    /// Each app wobbles at its own pace, like the real thing.
    private func jiggle(_ i: Int, at time: TimeInterval) -> Double {
        guard jiggling, !reduceMotion else { return 0 }
        return 3.4 * sin(time * (19 + Double(i % 4) * 1.3) + Double(i) * 1.9)
    }

    private var editMenu: some View {
        HStack {
            Text("Edit").font(.system(size: 11, weight: .semibold)).padding(.horizontal, 10).padding(.vertical, 5)
                .background(.white.opacity(0.85), in: Capsule())
                .overlay(alignment: .topLeading) {
                    if press {
                        Label("Add Widget", systemImage: "plus.square.on.square").font(.system(size: 10, weight: .medium))
                            .fixedSize()
                            .padding(8).background(.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
                            .offset(y: 30)
                            .transition(.scale(scale: 0.4, anchor: .topLeading).combined(with: .opacity))
                    }
                }
            Spacer()
        }
        .padding(.leading, 18).padding(.top, 26)
    }

    /// The widget picker, searching.
    private var picker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Capsule().fill(.black.opacity(0.15)).frame(width: 34, height: 4).frame(maxWidth: .infinity)
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 11))
                Text(typed == 0 ? "Search" : String(Self.name.prefix(typed)))
                    .font(.system(size: 12, weight: .medium))
                    .opacity(typed == 0 ? 0.4 : 1)
                Spacer()
            }
            .padding(9).background(Color.black.opacity(0.06), in: Capsule())
            if typed == Self.name.count {
                HStack(spacing: 9) {
                    FuzzyCloud(paws: false).frame(width: 22).frame(width: 30, height: 30)
                        .background(Color(hex: 0xF9D1D9), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    Text(Self.name).font(.system(size: 13, weight: .semibold))
                }
                .transition(.scale(scale: 0.6, anchor: .leading).combined(with: .opacity))
            }
            Spacer()
        }
        .padding(16)
        .frame(height: 250)
        .background(Color(hex: 0xF7F5F8), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .padding(.top, 150)
    }

    private var finger: CGPoint {
        switch step {
        case 0: CGPoint(x: 120, y: 300)
        case 1: press ? CGPoint(x: 86, y: 72) : CGPoint(x: 42, y: 40)
        default: typed == Self.name.count ? CGPoint(x: 80, y: 238) : CGPoint(x: 120, y: 196)
        }
    }

    // MARK: Acting it out

    private func act() async {
        // The apps keep jiggling from the long press until the widget's in.
        withAnimation(.easeOut(duration: 0.2)) {
            press = false
            typed = 0
            landed = false
            jiggling = step > 0
        }
        switch step {
        case 0:
            // Hold, they jiggle, let go; over again until she taps Next.
            while !Task.isCancelled {
                guard await pause(0.7) else { return }
                withAnimation(.easeInOut(duration: 0.8)) { press = true }
                guard await pause(0.8) else { return }
                tap(.medium)
                withAnimation(.easeOut(duration: 0.2)) { jiggling = true }
                guard await pause(2.6) else { return }
                withAnimation(.easeOut(duration: 0.3)) { press = false; jiggling = false }
                if reduceMotion { return }
            }
        case 1:
            guard await pause(0.8) else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { press = true }
        case 2:
            guard await pause(0.7) else { return }
            for count in 1...Self.name.count {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { typed = count }
                guard await pause(0.13) else { return }
            }
            guard await pause(0.5) else { return }
            withAnimation(.easeInOut(duration: 0.3)) { press = true }
        default:
            guard await pause(0.45) else { return }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.58)) { landed = true }
            guard await pause(0.35) else { return }
            tap(.soft)
            guard await pause(1.8) else { return }
            withAnimation(.easeOut(duration: 0.25)) { jiggling = false }
        }
    }

    /// False once she's moved to another step.
    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }

    private func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

/// She's seen how and there's still no widget: the cloud, crying about it.
/// "Show me how" cheers her up and plays the steps again.
struct SadCloudView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cheered = false
    @State private var showingHow = false

    var body: some View {
        if showingHow {
            WidgetTutorialView().transition(.opacity)
        } else {
            sad.transition(.opacity)
        }
    }

    private var sad: some View {
        VStack(spacing: 14) {
            Spacer()
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { time in
                scene(at: time.date.timeIntervalSinceReferenceDate)
            }
            .frame(width: 300, height: 250)
            .accessibilityHidden(true)
            Text(cheered ? "Yay!" : "It\u{2019}s lonely in here")
                .font(CycleType.title(28))
            Text(cheered ? " " : "Can I live on your Home Screen?")
                .font(CycleType.text(17))
                .multilineTextAlignment(.center)
            Spacer()
            VStack(spacing: 12) {
                Button(action: cheerUp) {
                    Text("Show me how").font(CycleType.strong(17))
                        .frame(maxWidth: .infinity, minHeight: 54).glass(Capsule())
                }
                Button { dismiss() } label: {
                    Text("Maybe later").font(CycleType.text(15)).opacity(0.7)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .disabled(cheered)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 12)
        .foregroundStyle(Color.cardInk)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(GlowBackdrop().ignoresSafeArea())
    }

    private func scene(at time: TimeInterval) -> some View {
        // A sniffle: two quick shudders, then a long sigh.
        let beat = time.truncatingRemainder(dividingBy: 2.6)
        let sniffle = reduceMotion || cheered || beat > 0.5 ? 0 : sin(beat * 38) * 2.2
        let sigh = reduceMotion ? 0 : sin(time * 1.6) * 0.012
        return ZStack {
            if !cheered && !reduceMotion {
                tear(x: 87, time: time, offset: 0)
                tear(x: 177, time: time, offset: 0.9)
            }
            FuzzyCloud(face: cheered ? .beaming : .sad, gloomy: !cheered)
                .frame(width: 210)
                .scaleEffect(x: 1 + sigh, y: 1 - sigh, anchor: .bottom)
                .offset(x: sniffle)
                .position(x: 130, y: 110)
            CloudPup(mood: .calm)
                .frame(width: 92)
                .position(x: 248, y: 168)
        }
        .scaleEffect(cheered ? 1.06 : 1)
    }

    /// One tear at a time, from under an eye down past the cloud.
    private func tear(x: CGFloat, time: TimeInterval, offset: Double) -> some View {
        let t = (time + offset).truncatingRemainder(dividingBy: 1.8) / 1.8
        return Image(systemName: "drop.fill")
            .font(.system(size: 15))
            .foregroundStyle(Color(hex: 0x7DB8F2))
            .position(x: x, y: 150 + 95 * t * t)
            .opacity(t < 0.75 ? 1 : (1 - t) * 4)
    }

    private func cheerUp() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) { cheered = true }
        Task {
            try? await Task.sleep(for: .seconds(1))
            withAnimation(.easeInOut(duration: 0.35)) { showingHow = true }
        }
    }
}

/// What to show someone with no Clutch widget: the steps, after her first
/// finished check-in or on opening the app. If she comes back and there's
/// still none, the sad cloud; once more a few days later, then never again.
/// The steps are always in her profile.
enum WidgetTutorial: String, Identifiable {
    case steps, sad

    var id: String { rawValue }

    private static let offeredKey = "widgetTutorial.offered"
    private static let sadCountKey = "widgetTutorial.sadCount"
    private static let sadDateKey = "widgetTutorial.sadDate"
    private static let maxSad = 2
    private static let daysBetween = 3

    static func next(now: Date = .now) async -> WidgetTutorial? {
        guard let due = due(now: now) else { return nil }
        // nil: iOS couldn't say. Don't look sad over a widget she may have.
        let placed: Int? = await withCheckedContinuation { done in
            WidgetCenter.shared.getCurrentConfigurations { done.resume(returning: try? $0.get().count) }
        }
        guard let placed else { return due == .steps ? due : nil }
        return placed == 0 ? due : nil
    }

    /// Which one's turn it is, if she has no widget.
    static func due(now: Date = .now, defaults: UserDefaults = .standard) -> WidgetTutorial? {
        guard defaults.bool(forKey: offeredKey) else { return .steps }
        guard defaults.integer(forKey: sadCountKey) < maxSad else { return nil }
        if let last = defaults.object(forKey: sadDateKey) as? Date,
           now < last.addingTimeInterval(Double(daysBetween) * 86_400) { return nil }
        return .sad
    }

    func markShown(now: Date = .now, defaults: UserDefaults = .standard) {
        switch self {
        case .steps:
            defaults.set(true, forKey: Self.offeredKey)
        case .sad:
            defaults.set(defaults.integer(forKey: Self.sadCountKey) + 1, forKey: Self.sadCountKey)
            defaults.set(now, forKey: Self.sadDateKey)
        }
    }

    #if DEBUG
    /// For the test presets: never, or from the top with `-offerWidget`.
    static func reset() {
        let offers = ProcessInfo.processInfo.arguments.contains("-offerWidget")
        UserDefaults.standard.set(!offers, forKey: offeredKey)
        UserDefaults.standard.set(offers ? 0 : maxSad, forKey: sadCountKey)
        UserDefaults.standard.removeObject(forKey: sadDateKey)
    }
    #endif
}

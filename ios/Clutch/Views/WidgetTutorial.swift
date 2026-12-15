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
                    Button { withAnimation { step = i } } label: {
                        Capsule().fill(i == step ? Color.rose : Color.rose.opacity(0.25)).frame(width: i == step ? 22 : 8, height: 8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Step \(i + 1)")
                }
            }
            Spacer(minLength: 0)
            Button { dismiss() } label: {
                Text("Got it")
                    .font(CycleType.strong(17))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .roseGlow(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
        }
        .foregroundStyle(Color.cardInk)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(GlowBackdrop().ignoresSafeArea())
        .task {
            // Plays through and starts over, unless motion is reduced:
            // then the dots move it along.
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.8))
                if Task.isCancelled { return }
                withAnimation(.easeInOut(duration: 0.45)) { step = (step + 1) % Self.steps.count }
            }
        }
    }
}

/// A Home Screen in miniature, doing each step.
private struct TutorialPhone: View {
    let step: Int

    @State private var press = false

    private let icons: [Color] = [0xFFB3C7, 0xA3E2DC, 0xFFD79A, 0xC6ADFF, 0xB9C98A, 0xFFC4A8, 0x9CC7F0, 0xF5A9D0, 0xD7E3A0, 0xBFD8F7, 0xFFCF9C, 0xE2C6FF].map { Color(hex: $0) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 36, style: .continuous)
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0xC9DDF7), Color(hex: 0xF3D4E8)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 14) {
                if step == 3 {
                    MascotSceneView(scene: .breakfast, hasFlower: true)
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 13), count: 4), spacing: 13) {
                    ForEach(icons.indices.dropLast(step == 3 ? 4 : 0), id: \.self) { i in
                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(icons[i])
                            .frame(width: 34, height: 34)
                            .rotationEffect(.degrees(step == 1 || step == 2 ? (i.isMultiple(of: 2) ? 3 : -3) : 0))
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 58)
            .animation(.easeInOut(duration: 0.15).repeatCount(step == 1 ? 6 : 1, autoreverses: true), value: step)

            if step == 1 {
                HStack {
                    Text("Edit").font(.system(size: 11, weight: .semibold)).padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.white.opacity(0.85), in: Capsule())
                        .overlay(alignment: .topLeading) {
                            VStack(alignment: .leading, spacing: 0) {
                                Label("Add Widget", systemImage: "plus.square.on.square").font(.system(size: 10, weight: .medium))
                                    .fixedSize()
                                    .padding(8).background(.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
                            }
                            .offset(y: 30)
                        }
                    Spacer()
                }
                .padding(.leading, 18).padding(.top, 26)
                .transition(.opacity)
            }
            if step == 2 {
                // The widget picker, searching.
                VStack(alignment: .leading, spacing: 12) {
                    Capsule().fill(.black.opacity(0.15)).frame(width: 34, height: 4).frame(maxWidth: .infinity)
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").font(.system(size: 11))
                        Text("Clutch").font(.system(size: 12, weight: .medium))
                        Spacer()
                    }
                    .padding(9).background(Color.black.opacity(0.06), in: Capsule())
                    HStack(spacing: 9) {
                        FuzzyCloud(paws: false).frame(width: 22).frame(width: 30, height: 30)
                            .background(Color(hex: 0xF9D1D9), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        Text("Clutch").font(.system(size: 13, weight: .semibold))
                    }
                    Spacer()
                }
                .padding(16)
                .frame(height: 250)
                .background(Color(hex: 0xF7F5F8), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .padding(.top, 150)
                .transition(.move(edge: .bottom))
            }

            // Her finger.
            Circle().fill(.white.opacity(0.75))
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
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
        .task(id: step) {
            press = false
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation(.easeInOut(duration: step == 0 ? 0.9 : 0.25)) { press = true }
        }
    }

    private var finger: CGPoint {
        switch step {
        case 0: CGPoint(x: 120, y: 300)
        case 1: CGPoint(x: 86, y: 72)
        default: CGPoint(x: 80, y: 228)
        }
    }
}

/// Shown once, after her first finished check-in or when she opens an
/// updated app, unless she already has a Clutch widget.
enum WidgetTutorial {
    private static let key = "widgetTutorial.shown"

    static func shouldOffer() async -> Bool {
        guard !UserDefaults.standard.bool(forKey: key) else { return false }
        let placed = await withCheckedContinuation { done in
            WidgetCenter.shared.getCurrentConfigurations { done.resume(returning: (try? $0.get()) ?? []) }
        }
        return placed.isEmpty
    }

    static func markShown() { UserDefaults.standard.set(true, forKey: key) }
}

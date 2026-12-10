import SwiftUI

/// Home once today's check-in is done: the cloud sitting in her cycle
/// wheel, where she is today, and a tap through to today's recap.
struct HomeCycleCloud: View {
    var onTap: () -> Void

    @StateObject private var model = TrackerModel()
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                CycleWheel(model: model, diameter: 196)
                if model.periodDay == nil, let phase = model.phase, let day = model.cycleDay {
                    HStack(spacing: 6) {
                        Image(systemName: phase.symbol)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 20, height: 20)
                            .background(phase.tint, in: Circle())
                        Text("Day \(day) \u{00B7} \(phase.title.lowercased()) \u{00B7} \(phase.meaning)")
                            .font(.custom("DMSans-Regular", size: 13))
                            .foregroundStyle(Color.ink)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.5), in: Capsule())
                }
                HStack(spacing: 8) {
                    Image(systemName: "hand.tap.fill")
                        .font(.system(size: 13))
                    Text("Tap the cloud for today")
                        .font(.custom("DMSans-Regular", size: 15))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .background(Color(hex: 0xD98AA5), in: Capsule())
                .shadow(color: Color(hex: 0xB0587F).opacity(0.3), radius: 10, y: 5)
                .scaleEffect(pulse ? 1.04 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: pulse)
                .onAppear { pulse = true }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens today's recap")
        .onReceive(NotificationCenter.default.publisher(for: .clutchHistoryChanged)) { _ in model.reload() }
    }
}

/// A one-off burst of sparkles, for the moment the bouquet's tucked away.
struct SparklePop: View {
    @State private var out = false

    private let sparks: [(angle: Double, distance: CGFloat, size: CGFloat, color: Color)] = [
        (-90, 46, 16, Color(red: 1, green: 0.84, blue: 0.45)),
        (-40, 40, 10, .white),
        (0, 48, 13, Color(hex: 0xE9A6BC)),
        (40, 38, 9, Color(red: 1, green: 0.84, blue: 0.45)),
        (90, 34, 11, .white),
        (140, 42, 14, Color(hex: 0xE9A6BC)),
        (180, 46, 10, Color(red: 1, green: 0.84, blue: 0.45)),
        (225, 40, 12, .white),
    ]

    var body: some View {
        ZStack {
            ForEach(sparks.indices, id: \.self) { i in
                let s = sparks[i]
                let radians = s.angle * .pi / 180
                Image(systemName: "sparkle")
                    .font(.system(size: s.size, weight: .bold))
                    .foregroundStyle(s.color)
                    .shadow(color: s.color.opacity(0.6), radius: 4)
                    .offset(x: out ? cos(radians) * s.distance : 0, y: out ? sin(radians) * s.distance : 0)
                    .scaleEffect(out ? 1 : 0.2)
                    .opacity(out ? 0 : 1)
            }
            Image(systemName: "sparkles")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color(red: 1, green: 0.84, blue: 0.45))
                .scaleEffect(out ? 1.4 : 0.4)
                .opacity(out ? 0 : 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.easeOut(duration: 0.9)) { out = true }
        }
    }
}

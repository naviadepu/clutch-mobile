import SwiftUI

/// The cycle page's "Anything else today?" Every symptom as a glass disc with its own
/// color. Tap and it lights up and is logged for the day; tap again to
/// take it off.
struct SymptomPicker: View {
    var date: Date = .now

    @State private var picked: Set<String> = []

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 18) {
            ForEach(Symptom.catalog) { symptom in
                let on = picked.contains(symptom.id)
                Button { toggle(symptom.id) } label: {
                    VStack(spacing: 8) {
                        GlowDisc(symbol: LogIcon.symptom(symptom.id), palette: Self.palette(symptom.id), on: on, size: 62)
                            .scaleEffect(on ? 1.05 : 1)
                        Text(symptom.label)
                            .font(on ? CycleType.strong(13) : CycleType.text(13))
                            .foregroundStyle(Color.cardInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: on)
                .accessibilityLabel(symptom.label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: .clutchHistoryChanged)) { _ in load() }
    }

    private static func palette(_ id: String) -> GlowPalette {
        switch id {
        case "cramps", "irritable": .rose
        case "cravings", "bloating": .amber
        case "low", "poor-sleep": .dusk
        case "anxious", "headache": .violet
        case "stressed": .aqua
        default: .pearl
        }
    }

    private func load() {
        picked = Set(DayLogStore.load(for: date)?.symptoms ?? [])
    }

    private func toggle(_ id: String) {
        var log = DayLogStore.loadOrCreate(for: Calendar.current.startOfDay(for: date))
        if log.symptoms.contains(id) {
            log.symptoms.removeAll { $0 == id }
        } else {
            log.symptoms.append(id)
            log.skipped.removeAll { $0 == id }
        }
        DayLogStore.save(log)
        picked = Set(log.symptoms)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        NotificationCenter.default.post(name: .clutchHistoryChanged, object: nil)
    }
}

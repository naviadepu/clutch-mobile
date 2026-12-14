import SwiftUI

/// "Anything else going on?" Every symptom as a little cloud acting out
/// how it feels. Tap to log it for the
/// day, tap again to take it off.
struct SymptomCloudPicker: View {
    var date: Date = .now

    @State private var picked: Set<String> = []

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(Symptom.catalog) { symptom in
                let on = picked.contains(symptom.id)
                Button { toggle(symptom.id) } label: {
                    VStack(spacing: 4) {
                        FuzzyCloud(face: Self.face(for: symptom.id), gloomy: symptom.id == "low", paws: false)
                            .frame(width: 78, height: 60)
                            .scaleEffect(on ? 1.08 : 1)
                            .overlay(alignment: .bottomTrailing) {
                                if on {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 22, height: 22)
                                        .background(Color(hex: 0xD98AA5), in: Circle())
                                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .frame(height: 66)
                            .background {
                                if on {
                                    Circle().fill(Color.strawberry.opacity(0.8)).frame(width: 78, height: 78).blur(radius: 6)
                                }
                            }
                        Text(symptom.label)
                            .font(.custom(on ? "DMSans-Regular" : "DMSans-Light", size: 12))
                            .foregroundStyle(Color.cardInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: on)
                .accessibilityLabel(symptom.label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: .clutchHistoryChanged)) { _ in load() }
    }

    /// Each cloud acts out its own symptom.
    static func face(for id: String) -> FuzzyCloud.Face {
        switch id {
        case "anxious": .anxious
        case "low": .sad
        case "irritable": .angry
        case "cramps": .ouch
        case "bloating": .puffed
        case "headache": .dizzy
        case "poor-sleep": .exhausted
        case "cravings": .craving
        case "stressed": .frazzled
        default: .soft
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

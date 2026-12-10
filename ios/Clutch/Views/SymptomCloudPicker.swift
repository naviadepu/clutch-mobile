import SwiftUI

/// "Anything else going on?" Every symptom as a little cloud wearing how
/// it feels, with the symptom's icon on its tummy. Tap to log it for the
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
                        ZStack(alignment: .bottomTrailing) {
                            FuzzyCloud(face: Self.face(for: symptom.id), gloomy: symptom.id == "low", paws: false)
                                .frame(width: 62, height: 46)
                                .scaleEffect(on ? 1.08 : 1)
                                .saturation(on ? 1 : 0.6)
                                .opacity(on ? 1 : 0.75)
                            Image(systemName: LogIcon.symptom(symptom.id))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(on ? .white : Color.cardInk)
                                .frame(width: 24, height: 24)
                                .background(on ? Color(hex: 0xD98AA5) : Color.white, in: Circle())
                                .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                                .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
                                .offset(x: 4, y: 4)
                        }
                        .frame(height: 56)
                        .background {
                            if on {
                                Circle().fill(Color.strawberry.opacity(0.7)).frame(width: 70, height: 70).blur(radius: 6)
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

    /// How each cloud looks for its symptom.
    static func face(for id: String) -> FuzzyCloud.Face {
        switch id {
        case "poor-sleep": .sleepy
        case "anxious", "stressed", "irritable": .focused
        case "cravings": .happy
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

import Foundation

/// The parts of the "log today" page, top to bottom. Every one is optional.
enum LogSection: String, CaseIterable, Identifiable {
    case flow, mood, energy, body, pain, sleep, feelings, exercise, appetite, skin, note

    var id: String { rawValue }

    var title: String {
        switch self {
        case .flow: "Period"
        case .mood: "Mood"
        case .energy: "Energy"
        case .body: "Body"
        case .pain: "Pain"
        case .sleep: "Last night's sleep"
        case .feelings: "Feelings"
        case .exercise: "Movement"
        case .appetite: "Appetite"
        case .skin: "Skin"
        case .note: "Note"
        }
    }

    /// The symptoms this section asks about.
    var symptomIDs: [String] {
        switch self {
        case .body: ["cramps", "bloating", "headache"] + Symptom.more.map(\.id)
        case .feelings: ["anxious", "low", "irritable", "stressed"]
        case .sleep: ["poor-sleep"]
        case .appetite: ["cravings"]
        default: []
        }
    }

    static func asking(about symptomID: String) -> LogSection? {
        allCases.first { $0.symptomIDs.contains(symptomID) }
    }
}

enum Exercise: String, CaseIterable, Identifiable {
    case walk, run, strength, yoga, dance, sports
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum SkinChange: String, CaseIterable, Identifiable {
    case breakout, oily, dry, sensitive
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// The scales that only live on the log page. Stored 1-up (pain from 0).
enum DetailScale {
    static let pain = ["None", "Mild", "Moderate", "Severe"]
    static let sleep = ["Poor", "Okay", "Good", "Great"]
    static let appetite = ["Less", "Usual", "More"]
    static let noteLimit = 500
}

/// Answering, one tap at a time. An answer she takes back becomes
/// "not logged", which is never the same as "no".
extension DayLog {
    /// Logged at all: yes, or an explicit no.
    func answered(_ section: LogSection) -> Bool {
        let ids = section.symptomIDs
        let spoke = ids.contains { symptoms.contains($0) || skipped.contains($0) }
        switch section {
        case .flow: return flow != nil || periodStarted || periodEnded
        case .mood: return mood != nil
        case .energy: return energy != nil
        case .body, .feelings: return spoke
        case .pain: return pain != nil
        case .sleep: return sleepQuality != nil || spoke
        case .exercise: return exercise != nil
        case .appetite: return appetite != nil || symptoms.contains("cravings")
        case .skin: return skin != nil
        case .note: return note != nil
        }
    }

    var answeredSections: [LogSection] { LogSection.allCases.filter(answered) }

    /// She said no to all of it.
    func saidNone(_ section: LogSection) -> Bool {
        let ids = section.symptomIDs
        return !ids.isEmpty && ids.allSatisfy(skipped.contains)
    }

    /// Her sleep answer. "Poor sleep" is also a symptom she can tap
    /// elsewhere, and that tap wins, so the two never disagree.
    var sleepQuality: Int? {
        if said("poor-sleep") { return 1 }
        return sleep == 1 ? nil : sleep
    }

    /// Records that she answered this section herself, or took it back.
    mutating func track(_ section: LogSection) {
        tracked.removeAll { $0 == section.rawValue }
        if answered(section) { tracked.append(section.rawValue) }
    }

    mutating func toggleSymptom(_ id: String) {
        if symptoms.contains(id) {
            symptoms.removeAll { $0 == id }
        } else {
            symptoms.append(id)
        }
        skipped.removeAll { $0 == id }
        if let section = LogSection.asking(about: id) { track(section) }
    }

    /// "None today", or back to not logged.
    mutating func toggleNone(_ section: LogSection) {
        let ids = section.symptomIDs
        let wasNone = saidNone(section)
        symptoms.removeAll(where: ids.contains)
        skipped.removeAll(where: ids.contains)
        if !wasNone { skipped += ids }
        track(section)
    }

    mutating func pickMood(_ level: Int) { mood = mood == level ? nil : level; track(.mood) }
    mutating func pickEnergy(_ level: Int) { energy = energy == level ? nil : level; track(.energy) }
    mutating func pickPain(_ level: Int) { pain = pain == level ? nil : level; track(.pain) }
    mutating func pickAppetite(_ level: Int) { appetite = appetite == level ? nil : level; track(.appetite) }

    mutating func pickSleep(_ quality: Int) {
        let next = sleepQuality == quality ? nil : quality
        symptoms.removeAll { $0 == "poor-sleep" }
        skipped.removeAll { $0 == "poor-sleep" }
        sleep = next
        if let next {
            if next == 1 { symptoms.append("poor-sleep") } else { skipped.append("poor-sleep") }
        }
        track(.sleep)
    }

    /// `nil` is the explicit "rest day".
    mutating func toggleExercise(_ kind: Exercise?) {
        exercise = Self.toggled(kind?.rawValue, in: exercise)
        track(.exercise)
    }

    /// `nil` is the explicit "clear".
    mutating func toggleSkin(_ change: SkinChange?) {
        skin = Self.toggled(change?.rawValue, in: skin)
        track(.skin)
    }

    mutating func write(note text: String) {
        let kept = String(text.prefix(DetailScale.noteLimit))
        note = kept.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : kept
        track(.note)
    }

    /// A list where `nil` is not logged and `[]` is an explicit none.
    private static func toggled(_ item: String?, in list: [String]?) -> [String]? {
        guard let item else { return list == [] ? nil : [] }
        var next = list ?? []
        if next.contains(item) { next.removeAll { $0 == item } } else { next.append(item) }
        return next.isEmpty ? nil : next
    }

    /// The log page's own answers in a word or two each, for "what you
    /// logged". The note is never included.
    var detailTitles: [(id: String, title: String)] {
        var items: [(id: String, title: String)] = []
        if flow == .spotting { items.append(("spotting", "Spotting")) }
        if let pain { items.append(("pain", pain == 0 ? "No pain" : "\(DetailScale.pain[min(pain, 3)]) pain")) }
        if let sleep = sleepQuality, sleep > 1 { items.append(("sleep", "\(DetailScale.sleep[min(sleep, 4) - 1]) sleep")) }
        if let exercise { items += exercise.isEmpty ? [("rest", "Rest day")] : exercise.compactMap(Exercise.init).map { ($0.id, $0.title) } }
        if let appetite { items.append(("appetite", ["Less appetite", "Usual appetite", "More appetite"][min(max(appetite, 1), 3) - 1])) }
        if let skin { items += skin.isEmpty ? [("clear", "Clear skin")] : skin.compactMap(SkinChange.init).map { ($0.id, "\($0.title) skin") } }
        return items
    }
}

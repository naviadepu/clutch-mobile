import Foundation

/// Small ideas for today, worked out from what she logged. Plain rules, no
/// UI and no AI: each rule reads the context and either offers an idea with
/// the reason for it, or stays quiet.
///
/// The phase on its own never triggers anything. Not everyone feels the
/// same in a phase, so an idea needs an answer she gave today, a pattern in
/// her own history, or a date that's coming up.
struct Suggestion: Identifiable, Equatable {
    enum Kind: String, CaseIterable { case comfort, move, eat, rest, plan }

    /// What the idea rests on, strongest first.
    enum Basis: String { case pattern, today, upcoming }

    /// Something she can do from the idea itself.
    enum Action: Equatable { case breathe, freePads }

    let id: String
    let kind: Kind
    let basis: Basis
    let title: String
    /// Why she's seeing it, in terms of her own logs.
    let why: String
    /// A line or two more, on the idea's page.
    let detail: String
    var source: Source?
    var action: Action?
    /// What "this helped" also records, so Clutch learns it for next time.
    var helper: Helper?
    var score: Double
}

/// Pages read in December 2026. Every health claim in a suggestion's
/// `detail` is on the page it cites.
struct Source: Equatable {
    let title: String
    let publisher: String
    let url: URL

    private init(_ title: String, _ publisher: String, _ url: String) {
        self.title = title
        self.publisher = publisher
        self.url = URL(string: url)!
    }

    static let painfulPeriods = Source("Dysmenorrhea: Painful Periods", "ACOG", "https://www.acog.org/womens-health/faqs/dysmenorrhea-painful-periods")
    static let periodPain = Source("Period pain", "NHS", "https://www.nhs.uk/symptoms/period-pain/")
    static let heavyBleeding = Source("Heavy Menstrual Bleeding", "ACOG", "https://www.acog.org/womens-health/faqs/heavy-menstrual-bleeding")
    static let headaches = Source("Headaches", "NHS", "https://www.nhs.uk/symptoms/headaches/")
    static let bloating = Source("Bloating", "NHS", "https://www.nhs.uk/symptoms/bloating/")
    static let nausea = Source("Feeling sick (nausea)", "NHS", "https://www.nhs.uk/symptoms/feeling-sick-nausea/")
    static let insomnia = Source("Insomnia", "NHS", "https://www.nhs.uk/conditions/insomnia/")
    static let tiredness = Source("Self-help tips to fight tiredness", "NHS", "https://www.nhs.uk/live-well/sleep-and-tiredness/self-help-tips-to-fight-fatigue/")
    static let breathing = Source("Breathing exercises for stress", "NHS", "https://www.nhs.uk/mental-health/self-help/guides-tools-and-activities/breathing-exercises-for-stress/")
    static let beingActive = Source("Be active for your mental health", "NHS", "https://www.nhs.uk/every-mind-matters/mental-wellbeing-tips/be-active-for-your-mental-health/")

    static let latePeriods = Source("Missed or late periods", "NHS", "https://www.nhs.uk/symptoms/missed-or-late-periods/")
    static let pregnancyTest = Source("Doing a pregnancy test", "NHS", "https://www.nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test/")

    static let all = [latePeriods, pregnancyTest, painfulPeriods, periodPain, heavyBleeding, headaches, bloating, nausea, insomnia, tiredness, breathing, beingActive]
}

/// Something worth a person, not a tip. Shown above the ideas, never mixed
/// in with them, and it can't be turned off.
struct CareNote: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let source: Source?
    /// A number to call, if there's one for this.
    var phone: String?
}

/// What she's told Clutch about the ideas themselves.
struct SuggestionFeedback: Codable, Equatable {
    /// When she said "not for me", by suggestion id.
    var hidden: [String: Date] = [:]
    /// Days she said it helped, by suggestion id.
    var helped: [String: [Date]] = [:]

    static let hiddenForDays = 30

    func isHidden(_ id: String, on date: Date) -> Bool {
        guard let since = hidden[id] else { return false }
        return date < since.addingTimeInterval(Double(Self.hiddenForDays) * 86_400)
    }
}

struct SuggestionEngine {
    let engine: CycleEngine
    let date: Date
    var feedback = SuggestionFeedback()

    /// More than this reads as homework.
    static let limit = 3

    private var today: DayLog? { engine.log(on: date) }

    // MARK: - What to show

    /// The best few, one of each kind so they don't repeat each other.
    func suggestions() -> [Suggestion] {
        let ranked = candidates()
            .filter { !feedback.isHidden($0.id, on: date) }
            .map { idea -> Suggestion in
                var idea = idea
                idea.score += goalBoost(idea) + min(Double(feedback.helped[idea.id]?.count ?? 0), 3) * 0.5
                return idea
            }
            .enumerated()
            .sorted { ($0.element.score, -$0.offset) > ($1.element.score, -$1.offset) }
            .map(\.element)
        var kinds: Set<Suggestion.Kind> = []
        return Array(ranked.filter { kinds.insert($0.kind).inserted }.prefix(Self.limit))
    }

    /// Whether she's said how she feels today; without it there's nothing
    /// to base a health idea on.
    var knowsToday: Bool {
        guard let today else { return false }
        return today.nothingToday || today.answeredSections.contains { $0 != .note && $0 != .flow }
    }

    // MARK: - When it's worth asking someone

    func careNotes() -> [CareNote] {
        var notes: [CareNote] = []
        if today?.pain == 3 {
            notes.append(CareNote(
                id: "severe-pain", title: "Severe pain is worth a call",
                detail: "If your pain is severe or worse than usual and pain relief hasn't helped, talk to a doctor today. If it feels like an emergency, call 911.",
                source: .periodPain))
        }
        if let start = engine.cycleStart(for: date) {
            let bleeding = bleedingRun(from: start)
            if bleeding > 7 {
                notes.append(CareNote(
                    id: "long-bleed", title: "\(bleeding) days of bleeding",
                    detail: "Bleeding for more than 7 days is a reason to check in with a doctor, even if it's normal for you.",
                    source: .heavyBleeding))
            }
        }
        if engine.currentRun(of: "low", endingOn: date) >= InsightCopy.supportAfterLowDays {
            notes.append(CareNote(
                id: "low-run", title: "It's been a low stretch",
                detail: "You've logged feeling low \(engine.currentRun(of: "low", endingOn: date)) days in a row. You don't have to carry it alone. You can call or text 988 any time.",
                source: nil, phone: "988"))
        }
        return notes
    }

    /// Logged bleeding days without a break, ending today or yesterday.
    private func bleedingRun(from start: Date) -> Int {
        let bled = { (day: Date) in engine.log(on: day)?.flow?.isBleeding == true }
        var end = engine.day(0, from: date)
        if !bled(end) { end = engine.day(-1, from: end) }
        var count = 0
        while bled(engine.day(-count, from: end)) { count += 1 }
        return count
    }

    // MARK: - Rules

    private func candidates() -> [Suggestion] {
        var ideas = upcoming()
        guard let today, knowsToday, !today.nothingToday else { return ideas }
        ideas += fromHerHistory(today)
        ideas += comfort(today) + movement(today) + food(today) + rest(today)
        return ideas
    }

    private func isTired(_ log: DayLog) -> Bool { (log.energy ?? 3) <= 2 }
    private func sleptBadly(_ log: DayLog) -> Bool { log.sleepQuality == 1 }
    private func isDown(_ log: DayLog) -> Bool { log.said("low") || (log.mood ?? 3) <= 2 }

    /// What has helped her before on a day like this, at least twice.
    private func fromHerHistory(_ today: DayLog) -> [Suggestion] {
        Symptom.all.compactMap { symptom -> Suggestion? in
            guard today.said(symptom.id) else { return nil }
            let stats = engine.stats(for: symptom.id)
            guard let helper = stats.topHelper, stats.topHelperCount >= 2 else { return nil }
            let kind: Suggestion.Kind = switch helper {
            case .walk: .move
            case .nap, .rest: .rest
            default: .comfort
            }
            // Never suggest moving through severe pain, whatever helped before.
            if kind == .move && today.pain == 3 { return nil }
            return Suggestion(
                id: "again-\(helper.rawValue)", kind: kind, basis: .pattern,
                title: "Try \(helper.phrase) again",
                why: "It helped \(stats.topHelperCount) times when you logged \(symptom.label).",
                detail: "This one comes from your own answers to \"what helped?\", not from general advice."
                    + (helper == .painRelief ? " Follow the label, and ask a pharmacist if you take anything else." : ""),
                helper: helper, score: 5 + Double(min(stats.topHelperCount, 6)) * 0.1)
        }
    }

    private func comfort(_ today: DayLog) -> [Suggestion] {
        var ideas: [Suggestion] = []
        // Once her own history says heat works, that version says it better.
        if today.said("cramps") || today.said("backache") {
            ideas.append(Suggestion(
                id: "warmth", kind: .comfort, basis: .today,
                title: "Something warm on your belly or back",
                why: because(today, ["cramps", "backache"]),
                detail: "A warm bath, a heat pad, or a hot water bottle wrapped in a towel can be soothing for cramps. Gentle massage is worth a try too.",
                source: .periodPain, helper: .heatingPad, score: 4 + Double(today.pain ?? 0) * 0.3))
        }
        if today.said("nausea") {
            ideas.append(Suggestion(
                id: "settle", kind: .comfort, basis: .today,
                title: "Fresh air and small sips",
                why: because(today, ["nausea"]),
                detail: "Fresh air, regular sips of a cold drink, and ginger or peppermint tea can help when you feel sick.",
                source: .nausea, score: 3.8))
        }
        return ideas
    }

    private func movement(_ today: DayLog) -> [Suggestion] {
        // She's moved already, or it hurts too much: leave it.
        guard today.exercise?.isEmpty != false, today.pain != 3 else { return [] }
        // She chose a rest day.
        if today.exercise == [] { return [] }

        let worn = isTired(today) || sleptBadly(today)
        let sore = today.said("cramps") || (today.pain ?? 0) >= 1
        if worn || sore || isDown(today) || today.said("stressed") || today.said("bloating") {
            let source: Source = sore ? .painfulPeriods : worn ? .tiredness : today.said("bloating") && !isDown(today) ? .bloating : .beingActive
            let detail = switch source {
            case .painfulPeriods: "Walking, swimming or yoga can ease cramps: moving helps your body make chemicals that block pain. Keep it easy, and skip it if it hurts more."
            case .tiredness: "Even one 15-minute walk can give you a bit of energy. If today needs to be a rest day, that counts too."
            case .bloating: "Moving can help when you're feeling bloated. A slow lap of the block is enough."
            default: "A short walk might lift your mood and quiet worry a little. Outside is even better."
            }
            return [Suggestion(
                id: "gentle-walk", kind: .move, basis: .today,
                title: worn ? "A short, easy walk, if you feel up to it" : "A gentle walk or a stretch",
                why: because(today, sore ? ["cramps"] : ["bloating", "stressed", "low"]),
                detail: detail, source: source, helper: .walk, score: worn ? 2.6 : 3)]
        }
        if (today.energy ?? 0) >= 4, (today.mood ?? 3) >= 3 {
            return [Suggestion(
                id: "workout", kind: .move, basis: .today,
                title: "A good day for the workout you like",
                why: "You logged \(LevelScale.energyTitles[min(today.energy ?? 4, 5) - 1].lowercased()) energy\(today.pain == 0 ? " and no pain" : "").",
                detail: "Being active releases feel-good hormones, and it's easier to enjoy when you already have the energy.",
                source: .beingActive, score: 3)]
        }
        return []
    }

    private func food(_ today: DayLog) -> [Suggestion] {
        if today.said("headache") {
            return [Suggestion(
                id: "water-meals", kind: .eat, basis: .today,
                title: "Water, and don't skip meals",
                why: because(today, ["headache"]),
                detail: "Drink plenty of water and eat something even if you don't feel like it. Skipping meals can make a headache worse.",
                source: .headaches, score: 3.6)]
        }
        if today.said("bloating") {
            return [Suggestion(
                id: "smaller-meals", kind: .eat, basis: .today,
                title: "Smaller meals, more often",
                why: because(today, ["bloating"]),
                detail: "Swapping big meals for smaller ones, with plenty of water, can ease bloating.",
                source: .bloating, score: 3.4)]
        }
        if isTired(today) || today.said("cravings") || today.appetite == 3 || today.appetite == 1 {
            return [Suggestion(
                id: "steady-meals", kind: .eat, basis: .today,
                title: "A proper meal, then a snack you like",
                why: because(today, ["cravings"]),
                detail: "Eating every 3 to 4 hours keeps your energy steadier than one big meal.",
                source: .tiredness, score: isTired(today) ? 3.2 : 2.8)]
        }
        return []
    }

    private func rest(_ today: DayLog) -> [Suggestion] {
        var ideas: [Suggestion] = []
        if sleptBadly(today) || (isTired(today) && today.sleepQuality == nil) {
            ideas.append(Suggestion(
                id: "wind-down", kind: .rest, basis: .today,
                title: "Skip late caffeine and wind down early",
                why: because(today, ["poor-sleep"]),
                detail: "Give yourself an hour to relax before bed, like a bath or a book, and get up at your usual time tomorrow. Try to skip coffee and tea in the 6 hours before bed.",
                source: .insomnia, score: sleptBadly(today) ? 3.7 : 3))
        }
        if today.said("anxious") || today.said("stressed") || today.said("irritable") {
            ideas.append(Suggestion(
                id: "breathe", kind: .rest, basis: .today,
                title: "A few minutes of slow breathing",
                why: because(today, ["anxious", "stressed", "irritable"]),
                detail: "Breathe in through your nose and out through your mouth, counting slowly to 5 each way. It works best after about 5 minutes.",
                source: .breathing, action: .breathe, score: 3.65))
        }
        return ideas
    }

    /// Dates, not feelings, so these show even before she's logged today.
    private func upcoming() -> [Suggestion] {
        var ideas: [Suggestion] = []
        if !engine.isOnPeriod(date), let window = engine.nextPeriodWindow(after: date) {
            let away = engine.days(from: date, to: window.earliest)
            if window.isLate || away <= 3 {
                let when = window.isLate || away <= 0 ? "any day now" : DetailsData.range(window.earliest, window.latest)
                ideas.append(Suggestion(
                    id: "pack", kind: .plan, basis: .upcoming,
                    title: "Put a pad in your bag",
                    why: "Your next period is estimated \(when).",
                    detail: "It's an estimate from the periods you've logged, so it can be a few days off either way.",
                    action: .freePads, score: 3.5))
            }
        }
        // Tomorrow or the day after is usually harder for her, and today isn't.
        let hard = engine.usualHardPositions
        let isHard = { (offset: Int) in engine.position(for: engine.day(offset, from: date)).map(hard.contains) ?? false }
        if !hard.isEmpty, !isHard(0), let offset = [1, 2].first(where: isHard) {
            let name = offset == 1 ? "tomorrow" : engine.day(2, from: date).formatted(.dateTime.weekday(.wide))
            ideas.append(Suggestion(
                id: "lighten", kind: .plan, basis: .pattern,
                title: "Keep \(name) a little lighter",
                why: "Those days have often been harder in your past cycles.",
                detail: "If you can move something big, this is a good time to. It may not happen this time, but it has at least half the time you've logged.",
                score: 4.2))
        }
        return ideas
    }

    // MARK: - Reasons

    /// "You logged cramps, low energy and poor sleep." Only ever things she
    /// logged today, the ones that matter to the idea first.
    private func because(_ log: DayLog, _ first: [String]) -> String {
        var reasons = first.filter { log.said($0) }.compactMap { Symptom.named($0)?.label }
        if let pain = log.pain, pain >= 1, first.contains("cramps") {
            reasons.append("\(DetailScale.pain[min(pain, 3)].lowercased()) pain")
        }
        if isTired(log) { reasons.append("low energy") }
        if sleptBadly(log), !reasons.contains("poor sleep") { reasons.append("poor sleep") }
        if reasons.isEmpty, let mood = log.mood, mood <= 2 { reasons.append("a \(mood == 1 ? "rough" : "low") mood") }
        if reasons.isEmpty, let appetite = log.appetite { reasons.append(appetite == 1 ? "less appetite" : appetite == 3 ? "more appetite" : "your appetite") }
        let picked = Array(reasons.prefix(3))
        guard let last = picked.last else { return "From what you logged today." }
        return "You logged " + (picked.count == 1 ? last : picked.dropLast().joined(separator: ", ") + " and " + last) + "."
    }

    /// The goals she picked nudge the order, never what's true.
    private func goalBoost(_ idea: Suggestion) -> Double {
        let goals = engine.profile.goals ?? []
        var boost = 0.0
        if goals.contains(.pain), idea.kind == .comfort { boost += 0.4 }
        if goals.contains(.mood), idea.id == "breathe" || idea.kind == .move { boost += 0.4 }
        if goals.contains(.energy), idea.kind == .rest || idea.kind == .eat { boost += 0.4 }
        if goals.contains(.planning), idea.kind == .plan { boost += 0.4 }
        return boost
    }
}

/// Her answers about the ideas, kept on this phone.
enum SuggestionStore {
    private static let key = "suggestions.feedback"

    static func load() -> SuggestionFeedback {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(SuggestionFeedback.self, from: $0) } ?? SuggestionFeedback()
    }

    static func save(_ feedback: SuggestionFeedback) {
        guard let data = try? JSONEncoder().encode(feedback) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    static func isHelpful(_ idea: Suggestion, on date: Date) -> Bool {
        load().helped[idea.id]?.contains { Calendar.current.isDate($0, inSameDayAs: date) } == true
    }

    /// "This helped", or taking that back. Also goes in the day's log, where
    /// her "what helped" patterns come from.
    static func toggleHelpful(_ idea: Suggestion, on date: Date) {
        var feedback = load()
        let day = Calendar.current.startOfDay(for: date)
        let was = isHelpful(idea, on: day)
        var days = (feedback.helped[idea.id] ?? []).filter { !Calendar.current.isDate($0, inSameDayAs: day) }
        if !was { days.append(day) }
        feedback.helped[idea.id] = days.isEmpty ? nil : days
        save(feedback)
        if let helper = idea.helper, var log = DayLogStore.load(for: day) {
            log.helped.removeAll { $0 == helper.rawValue }
            if !was { log.helped.append(helper.rawValue) }
            DayLogStore.save(log)
        }
    }

    static func hide(_ idea: Suggestion, on date: Date) {
        var feedback = load()
        feedback.hidden[idea.id] = date
        save(feedback)
    }

    static func unhide(_ idea: Suggestion) {
        var feedback = load()
        feedback.hidden[idea.id] = nil
        save(feedback)
    }
}

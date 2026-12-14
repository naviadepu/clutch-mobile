import Foundation

/// Something that keeps happening in her own logs. Never a general fact
/// about cycles, and never shown until it has repeated: `times` of `outOf`
/// is on the card, so she can judge it herself.
struct PersonalInsight: Identifiable, Equatable {
    enum Kind: Equatable {
        case flag, timing, energy, helper, sleep, movement, together, length
    }

    let kind: Kind
    /// What it's about, for the picture: symptom ids, or a helper's.
    var subjects: [String] = []
    let title: String
    let detail: String
    var times = 0
    var outOf = 0
    /// "cycles", "times": what `outOf` counts.
    var unit = "cycles"
    /// When it may come round next. Always worded as an estimate.
    var next: String?
    /// Average energy in each week of her cycle, for the little bars.
    var weeks: [Double?] = []

    var id: String { "\(kind)-" + subjects.joined(separator: "+") }
}

struct PersonalInsights {
    let engine: CycleEngine
    let date: Date
    private let cycles: [CycleEngine.Cycle]
    private let today: Date

    static let limit = 4
    static let cyclesNeeded = 2
    /// Days on each side before two kinds of day are compared.
    static let daysToCompare = 4

    init(engine: CycleEngine, date: Date) {
        self.engine = engine
        self.date = date
        today = engine.calendar.startOfDay(for: date)
        cycles = engine.usableCycles
    }

    var cyclesLogged: Int { min(cycles.count, Self.cyclesNeeded) }

    /// The most useful few: what may be worth a doctor, what's coming, then
    /// the rest.
    func all() -> [PersonalInsight] {
        let found = flags() + timings() + [energyWeek(), helper(), sleep(), movement()].compactMap { $0 } + together() + [length()].compactMap { $0 }
        let coming = found.filter { $0.kind != .flag && $0.next != nil }
        let ordered = found.filter { $0.kind == .flag } + coming + found.filter { $0.kind != .flag && $0.next == nil }
        return Array(ordered.prefix(Self.limit))
    }

    // MARK: - Worth mentioning

    private func flags() -> [PersonalInsight] {
        Symptom.all.filter { engine.isFlagged(engine.stats(for: $0.id)) }.prefix(1).map {
            PersonalInsight(
                kind: .flag, subjects: [$0.id], title: Self.sentence([$0.label]),
                detail: "More days than usual for you, 3 cycles in a row. Might be worth mentioning to a doctor.",
                times: 3, outOf: 3)
        }
    }

    // MARK: - When things start

    private enum Anchor: Hashable {
        case before(Int), on(Int)
    }

    /// Symptoms that begin around the same point in most of her cycles.
    /// Ones that start together share a row.
    private func timings() -> [PersonalInsight] {
        guard cycles.count >= Self.cyclesNeeded else { return [] }
        var groups: [(anchor: Anchor, ids: [String], times: Int)] = []
        for symptom in Symptom.all {
            guard let (anchor, times) = usualStart(of: symptom.id) else { continue }
            if let i = groups.firstIndex(where: { $0.anchor == anchor }) {
                groups[i].ids.append(symptom.id)
                groups[i].times = min(groups[i].times, times)
            } else {
                groups.append((anchor, [symptom.id], times))
            }
        }
        return groups.sorted { $0.times > $1.times }.prefix(2).map { group in
            let ids = Array(group.ids.prefix(3))
            let when = switch group.anchor {
            case let .before(days): "Usually from about \(days) day\(days == 1 ? "" : "s") before your period."
            case let .on(day): "Usually from day \(day) of your period."
            }
            return PersonalInsight(
                kind: .timing, subjects: ids, title: Self.sentence(ids.compactMap { Symptom.named($0)?.label }),
                detail: when, times: group.times, outOf: cycles.count, next: next(group.anchor))
        }
    }

    /// Where its first run usually begins, if at least half of her cycles
    /// (and two or more) have one starting within two days of that.
    private func usualStart(of id: String) -> (Anchor, Int)? {
        // Each cycle's run starts, counted from its first day and back from
        // the next period.
        var fromStart: [[Int]] = [], toEnd: [[Int]] = []
        for cycle in cycles {
            let starts = (0..<cycle.length).filter { i in
                let day = engine.day(i, from: cycle.start)
                return engine.said(id, on: day) && !engine.said(id, on: engine.day(-1, from: day))
            }
            guard !starts.isEmpty else { continue }
            fromStart.append(starts.map { $0 + 1 })
            toEnd.append(starts.map { cycle.length - $0 })
        }
        func agreeing(_ perCycle: [[Int]]) -> (middle: Int, count: Int)? {
            guard let middle = CycleEngine.median(perCycle.compactMap(\.first).map(Double.init)).map({ Int($0.rounded()) }) else { return nil }
            let count = perCycle.filter { $0.contains { abs($0 - middle) <= 2 } }.count
            return count >= 2 && Double(count) / Double(cycles.count) >= 0.5 ? (middle, count) : nil
        }
        if let start = agreeing(fromStart), start.middle <= engine.usualPeriodLength { return (.on(start.middle), start.count) }
        if let end = agreeing(toEnd), end.middle <= 10 { return (.before(end.middle), end.count) }
        return nil
    }

    /// Only within the next two weeks, and only with a period estimate that
    /// hasn't already passed.
    private func next(_ anchor: Anchor) -> String? {
        guard let window = engine.nextPeriodWindow(after: today), !window.isLate else { return nil }
        let day = switch anchor {
        case let .before(days): engine.day(-days, from: window.likely)
        case let .on(day): engine.day(day - 1, from: window.likely)
        }
        let away = engine.days(from: today, to: day)
        if away > 14 { return nil }
        return away <= 0 ? "May be around now" : "May start around \(day.formatted(.dateTime.month(.abbreviated).day()))"
    }

    // MARK: - Energy through the cycle

    private func energyWeek() -> PersonalInsight? {
        guard cycles.count >= Self.cyclesNeeded else { return nil }
        let perCycle = cycles.map { cycle -> [Double?] in
            var weeks: [[Double]] = [[], [], [], []]
            for i in 0..<cycle.length {
                if let energy = engine.log(on: engine.day(i, from: cycle.start))?.energy { weeks[min(i / 7, 3)].append(Double(energy)) }
            }
            return weeks.map { $0.count >= 2 ? CycleEngine.mean($0) : nil }
        }
        let averages = (0..<4).map { week in CycleEngine.mean(perCycle.compactMap { $0[week] }) }
        guard averages.allSatisfy({ $0 != nil }),
              let best = (0..<4).max(by: { averages[$0]! < averages[$1]! }),
              let rest = CycleEngine.mean((0..<4).filter { $0 != best }.map { averages[$0]! }),
              averages[best]! - rest >= 0.5 else { return nil }
        let times = perCycle.filter { weeks in weeks[best].map { top in weeks.compactMap { $0 }.allSatisfy { $0 <= top } } ?? false }.count
        guard times >= 2, Double(times) / Double(cycles.count) >= 0.5 else { return nil }

        var next: String?
        if let start = engine.cycleStart(for: today), let cycleDay = engine.cycleDay(for: today), engine.nextPeriodWindow(after: today)?.isLate == false {
            let first = best * 7 + 1
            if cycleDay < first {
                next = "May start around \(engine.day(first - 1, from: start).formatted(.dateTime.month(.abbreviated).day()))"
            } else if cycleDay < first + 7 {
                next = "May be around now"
            }
        }
        return PersonalInsight(
            kind: .energy, title: "More energy in week \(best + 1)",
            detail: best == 3 ? "Usually from day 22 of your cycle." : "Usually days \(best * 7 + 1) to \(best * 7 + 7) of your cycle.",
            times: times, outOf: cycles.count, next: next, weeks: averages)
    }

    // MARK: - What helps

    private func helper() -> PersonalInsight? {
        guard let top = engine.helperRanking.first, top.count >= 2, Double(top.count) / Double(top.outOf) >= 0.5 else { return nil }
        return PersonalInsight(
            kind: .helper, subjects: [top.helper.rawValue], title: Self.sentence([top.helper.phrase]),
            detail: "What you say helps most on hard days.", times: top.count, outOf: top.outOf, unit: "times")
    }

    // MARK: - Two kinds of day

    private func sleep() -> PersonalInsight? {
        let nights = engine.logs.filter { $0.sleepQuality != nil && $0.energy != nil }
        let poor = nights.filter { $0.sleepQuality! <= 2 }, good = nights.filter { $0.sleepQuality! >= 3 }
        return compare(poor, with: good, \.energy, by: 0.7).map {
            PersonalInsight(
                kind: .sleep, subjects: ["poor-sleep"], title: "Less energy after a bad night",
                detail: "Your energy was lower than on days you slept well.", times: $0, outOf: poor.count, unit: "days")
        }
    }

    private func movement() -> PersonalInsight? {
        // Only days she said either way: not logging isn't a rest day.
        let days = engine.logs.filter { $0.exercise != nil && $0.mood != nil }
        let moved = days.filter { $0.exercise?.isEmpty == false }, rested = days.filter { $0.exercise == [] }
        return compare(moved, with: rested, \.mood, by: 0.5, higher: true).map {
            PersonalInsight(
                kind: .movement, title: "Better moods on days you move",
                detail: "Your mood was higher than on your rest days.", times: $0, outOf: moved.count, unit: "days")
        }
    }

    /// How many of `days` sit on the expected side of the other days'
    /// average, if the averages are `gap` apart and most days agree.
    private func compare(_ days: [DayLog], with others: [DayLog], _ value: KeyPath<DayLog, Int?>, by gap: Double, higher: Bool = false) -> Int? {
        guard days.count >= Self.daysToCompare, others.count >= Self.daysToCompare else { return nil }
        let a = days.compactMap { $0[keyPath: value].map(Double.init) }, b = others.compactMap { $0[keyPath: value].map(Double.init) }
        guard let mine = CycleEngine.mean(a), let usual = CycleEngine.mean(b), (higher ? mine - usual : usual - mine) >= gap else { return nil }
        let agreeing = a.filter { higher ? $0 > usual : $0 < usual }.count
        return Double(agreeing) / Double(a.count) >= 0.6 ? agreeing : nil
    }

    /// Two symptoms that mostly come on the same days, and much less often
    /// apart. Works before she has full cycles.
    private func together() -> [PersonalInsight] {
        let asked = engine.logs.filter { !$0.symptoms.isEmpty || !$0.skipped.isEmpty || $0.nothingToday }
        guard asked.count >= 8 else { return [] }
        var best: (ids: [String], both: Int, rarer: Int, lift: Double)?
        for (i, a) in Symptom.all.enumerated() {
            let withA = asked.filter { $0.said(a.id) }
            guard withA.count >= 3 else { continue }
            for b in Symptom.all.dropFirst(i + 1) {
                let countB = asked.filter { $0.said(b.id) }.count
                let both = withA.filter { $0.said(b.id) }.count
                let rarer = min(withA.count, countB)
                guard both >= 3, Double(both) / Double(rarer) >= 0.6 else { continue }
                let lift = Double(both * asked.count) / Double(withA.count * countB)
                guard lift >= 1.5, lift > (best?.lift ?? 0) else { continue }
                best = ([a.id, b.id], both, rarer, lift)
            }
        }
        guard let best else { return [] }
        return [PersonalInsight(
            kind: .together, subjects: best.ids, title: Self.sentence(best.ids.compactMap { Symptom.named($0)?.label }),
            detail: "These often show up on the same day.", times: best.both, outOf: best.rarer, unit: "days")]
    }

    // MARK: - Length

    private func length() -> PersonalInsight? {
        let lengths = engine.plausibleCycles.suffix(6).map(\.length)
        guard lengths.count >= 3, let low = lengths.min(), let high = lengths.max() else { return nil }
        return PersonalInsight(
            kind: .length, title: low == high ? "\(low)-day cycles" : "\(low) to \(high)-day cycles",
            detail: high - low <= 7 ? "Pretty steady, from your last \(lengths.count)." : "They vary, so estimates stay wide. From your last \(lengths.count).")
    }

    /// "Cramps, backache and headache", capitalized.
    private static func sentence(_ words: [String]) -> String {
        guard let last = words.last else { return "" }
        let text = words.count == 1 ? last : words.dropLast().joined(separator: ", ") + " and " + last
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

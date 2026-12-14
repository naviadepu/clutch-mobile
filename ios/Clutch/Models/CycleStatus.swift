import Foundation

/// Where she is today, and how Clutch knows: a period she logged, an
/// estimate, or an honest "can't say". Every screen that names a phase
/// reads this, so they never disagree or present a guess as a fact.
struct CycleStatus: Equatable {
    enum Kind: Equatable {
        /// On her period. `isLogged` is false when today is only inside her
        /// usual period length and she hasn't logged bleeding.
        case period(day: Int, isLogged: Bool)
        /// Follicular, ovulation or luteal. Always an estimate.
        case estimated(CycleEngine.Phase)
        /// Past the predicted window with no period logged.
        case late(days: Int)
        /// No phase can honestly be named.
        case unavailable(Reason)
    }

    enum Reason: Equatable {
        case noPeriodLogged
        /// Hormonal birth control usually changes or stops ovulation.
        case hormonalBirthControl
        /// "Not sure" in onboarding, and no full cycle logged yet.
        case unknownCycleLength
        /// Her cycles differ by `days`, too much to place ovulation.
        case irregular(days: Int)
        /// So long since the last logged period that one was likely missed.
        case longGap(days: Int)
    }

    let kind: Kind
    /// Day 1 is the first day of her last known period.
    let cycleDay: Int?
    /// The next period, when there's enough to predict one.
    let window: CycleEngine.PeriodWindow?

    var phase: CycleEngine.Phase? {
        switch kind {
        case .period: .period
        case let .estimated(phase): phase
        case .late, .unavailable: nil
        }
    }
}

extension CycleEngine {
    /// Days since the last period after which one was probably missed
    /// (the same cut-off `plausibleCycles` uses).
    static let longGapDays = 60

    var usesHormonalBirthControl: Bool {
        switch profile.birthControl?.effective {
        case .pillPatchOrRing, .hormonalIUD, .implantOrShot: true
        default: false
        }
    }

    /// She said how long her cycles are, or has logged at least one.
    var knowsCycleLength: Bool { profile.cycleLength != nil || !plausibleCycles.isEmpty }

    var knowsPeriodLength: Bool {
        profile.periodLength != nil || periodStarts.compactMap(loggedPeriodDays).count >= 2
    }

    /// Hormonal IUDs, implants and shots often stop periods altogether, so
    /// a next one is only predicted once her own logs show a rhythm.
    var canPredictPeriod: Bool {
        switch profile.birthControl?.effective {
        case .hormonalIUD, .implantOrShot: plausibleCycles.count >= 2
        default: true
        }
    }

    /// Longest minus shortest of her recent cycles.
    var recentVariation: Int? {
        let lengths = plausibleCycles.suffix(6).map(\.length)
        guard lengths.count >= 2, let low = lengths.min(), let high = lengths.max() else { return nil }
        return high - low
    }

    /// Why the phases between periods can't be estimated for her, if they
    /// can't. `nil` means they can.
    var phaseBlocker: CycleStatus.Reason? {
        if periodStarts.isEmpty { return .noPeriodLogged }
        if usesHormonalBirthControl { return .hormonalBirthControl }
        if let variation = recentVariation, variation > allowedVariation { return .irregular(days: variation) }
        if !knowsCycleLength { return .unknownCycleLength }
        return nil
    }

    /// Bleeding she logged (or the start date she gave), not days filled in
    /// from her usual period length.
    func isPeriodLogged(on date: Date) -> Bool {
        if let log = log(on: date), log.periodStarted || log.flow?.isBleeding == true { return true }
        return profile.lastPeriodStart.map { calendar.isDate($0, inSameDayAs: date) } ?? false
    }

    func status(on date: Date) -> CycleStatus {
        guard let start = cycleStart(for: date), let cycleDay = cycleDay(for: date) else {
            return CycleStatus(kind: .unavailable(.noPeriodLogged), cycleDay: nil, window: nil)
        }
        let window = nextPeriodWindow(after: date)
        func status(_ kind: CycleStatus.Kind) -> CycleStatus {
            CycleStatus(kind: kind, cycleDay: cycleDay, window: window)
        }

        if let periodDay = periodDay(for: date) {
            return status(.period(day: periodDay, isLogged: isPeriodLogged(on: date)))
        }
        // Without predictions (an implant, say) a long gap is expected.
        if cycleDay > Self.longGapDays, canPredictPeriod {
            return CycleStatus(kind: .unavailable(.longGap(days: cycleDay - 1)), cycleDay: cycleDay, window: nil)
        }
        if let blocker = phaseBlocker { return status(.unavailable(blocker)) }
        if window?.isLate == true {
            return status(.late(days: max(1, days(from: day(predictedCycleLength, from: start), to: date))))
        }
        let found = phaseSpans.first { ($0.firstDay...$0.lastDay).contains(cycleDay) }?.phase ?? .luteal
        // Her period ended early: those days count as follicular.
        return status(.estimated(found == .period ? .follicular : found))
    }
}

/// The words for a `CycleStatus`. Plain language, and never certain about
/// something she didn't log.
enum CycleStatusCopy {
    static func title(_ status: CycleStatus) -> String {
        switch status.kind {
        case let .period(day, _): return "Period, day \(day)"
        case let .estimated(phase): return phase.title
        case .late: return "Period may be late"
        case .unavailable(.noPeriodLogged): return "No period logged yet"
        case .unavailable: return status.cycleDay.map { "Cycle day \($0)" } ?? "Your cycle"
        }
    }

    /// The small tag beside the title. "Estimated ovulation" already says it.
    static func badge(_ status: CycleStatus) -> String? {
        switch status.kind {
        case let .period(_, isLogged): isLogged ? "Logged" : "Estimated"
        case .estimated(.ovulation): nil
        case .estimated, .late: "Estimated"
        case .unavailable: nil
        }
    }

    /// A few words, only when the phase name alone doesn't say it.
    static func explanation(_ status: CycleStatus, engine: CycleEngine) -> String? {
        switch status.kind {
        case .period(_, isLogged: true), .estimated:
            return nil
        case .period(_, isLogged: false):
            return engine.log(on: engine.calendar.startOfDay(for: .now))?.flow == .spotting ? "Spotting logged today" : "No bleeding logged today"
        case let .late(days):
            return "\(days) day\(days == 1 ? "" : "s") past the estimate"
        case let .unavailable(reason):
            switch reason {
            case .noPeriodLogged: return "Log your period to start"
            case .hormonalBirthControl: return "No phases on hormonal birth control"
            case .unknownCycleLength: return "Phases show after your next period"
            case let .irregular(days): return "Your cycles vary by \(days) days, so no phase guess"
            case .longGap: return "Missed logging a period? Add it in Cycle"
            }
        }
    }

    /// "Dec 14 to 16", "any day now", or nil with nothing to go on. A
    /// window that's already open starts today, not in the past.
    static func window(_ status: CycleStatus, engine: CycleEngine, on date: Date) -> String? {
        guard let window = status.window else { return nil }
        if window.isLate { return "any day now" }
        return DetailsData.range(max(window.earliest, engine.calendar.startOfDay(for: date)), window.latest)
    }

    /// Days to the likely start: "in about 3 days".
    static func countdown(_ status: CycleStatus, engine: CycleEngine, on date: Date) -> String? {
        guard let window = status.window else { return nil }
        if window.isLate { return "any day now" }
        switch engine.days(from: date, to: window.likely) {
        case ...0: return "any day now"
        case 1: return "in about 1 day"
        case let days: return "in about \(days) days"
        }
    }

    /// What the estimates rest on.
    static func basis(_ engine: CycleEngine) -> String? {
        guard !engine.periodStarts.isEmpty, engine.canPredictPeriod else { return nil }
        switch min(engine.plausibleCycles.count, CycleEngine.predictionCycles) {
        case 2...: return "Estimated from your last \(min(engine.plausibleCycles.count, CycleEngine.predictionCycles)) cycles"
        default:
            if engine.profile.cycleLength != nil { return "Estimated from the cycle length you gave" }
            return engine.knowsCycleLength ? "Estimated from your last cycle" : "A rough range until you've logged a full cycle"
        }
    }

    /// "Day 26 · Luteal phase (estimated)", for one-line headers.
    static func line(_ status: CycleStatus) -> String {
        switch status.kind {
        case let .period(day, isLogged): return "Period, day \(day)" + (isLogged ? "" : " (estimated)")
        case .estimated(.ovulation): return "Day \(status.cycleDay ?? 1) \u{00B7} Estimated ovulation"
        case let .estimated(phase): return "Day \(status.cycleDay ?? 1) \u{00B7} \(phase.title) (estimated)"
        case .late: return "Day \(status.cycleDay ?? 1) \u{00B7} Period may be late"
        case .unavailable: return status.cycleDay.map { "Day \($0) of your cycle" } ?? "Cycle day not known yet"
        }
    }
}

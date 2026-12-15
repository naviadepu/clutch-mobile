import Foundation
import WidgetKit

/// Keeps the cloud widget in step with her logs: works out the next few
/// weeks of cycle state and hands it to the widget through the App Group.
enum WidgetBridge {
    private static var refreshPending = false

    /// Coalesces bursts of saves into one refresh on the next run loop.
    static func setNeedsRefresh() {
        guard !refreshPending else { return }
        refreshPending = true
        DispatchQueue.main.async {
            refreshPending = false
            refresh()
        }
    }

    static func refresh(now: Date = .now) {
        let logs = DayLogStore.allLogs()
        let profile = CycleProfile.load() ?? CycleProfile()
        let snapshot = snapshot(logs: logs, profile: profile, now: now)
        snapshot.save()
        Task { await GentleNudges.refreshHardDay(snapshot: snapshot, now: now) }
        for kind in [ClutchShared.widgetKind, ClutchShared.ringKind] { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
    }

    static func snapshot(logs: [DayLog], profile: CycleProfile, now: Date, calendar: Calendar = .current) -> CycleSnapshot {
        let engine = CycleEngine(logs: logs, profile: profile, calendar: calendar)
        let hardPositions = engine.usualHardPositions
        let today = calendar.startOfDay(for: now)
        let predictedNext = engine.nextStart(after: today)

        var snapshot = CycleSnapshot()
        for log in logs { if let mood = log.mood { snapshot.moods[CycleSnapshot.dayKey(for: log.date, calendar: calendar)] = mood } }
        snapshot.loggedDays = Set(logs.filter { $0.completed || $0.nothingToday }.map { CycleSnapshot.dayKey(for: $0.date, calendar: calendar) })

        snapshot.touchedDays = Set(logs.filter { $0.isLogged || $0.completed }.map { CycleSnapshot.dayKey(for: $0.date, calendar: calendar) })

        for offset in 0..<21 {
            let day = engine.day(offset, from: today)
            let cycleDay = engine.cycleDay(for: day)
            var daysUntil = predictedNext.map { engine.days(from: day, to: $0) }
            if let d = daysUntil, d <= 0 { daysUntil = nil }

            let kind: CycleDayState.Kind
            // A predicted period is never shown as one that's happening: from
            // the predicted day the cloud keeps packing until she logs it.
            let due = predictedNext.map { (0..<7).contains(engine.days(from: $0, to: day)) } ?? false
            if engine.isOnPeriod(day) || engine.log(on: day)?.flow?.isBleeding == true {
                kind = .period
            } else if let position = engine.position(for: day), hardPositions.contains(position) {
                kind = .hard
            } else if due || (daysUntil ?? .max) <= 2 {
                kind = .beforePeriod
            } else {
                kind = .normal
            }
            if engine.isNearPredictedPeriod(day) && !engine.isOnPeriod(day) && offset <= 7 {
                snapshot.offersPeriodStart.insert(CycleSnapshot.dayKey(for: day, calendar: calendar))
            }
            snapshot.ring[CycleSnapshot.dayKey(for: day, calendar: calendar)] = engine.ringDay(on: day)
            snapshot.days[CycleSnapshot.dayKey(for: day, calendar: calendar)] = CycleDayState(kind: kind, cycleDay: cycleDay, daysUntilPeriod: daysUntil)
        }
        return snapshot
    }
}

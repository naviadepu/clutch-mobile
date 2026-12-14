import Combine
import Foundation

/// Every period edit goes through here: start, end, take a day off, set a
/// day's flow. Each one can be undone from the little bar that follows it,
/// and the widget's "period started" taps are applied here too.
@MainActor
enum PeriodEditor {
    // MARK: Undoable edits

    /// What the days around an edit looked like before it, to put back.
    struct Snapshot {
        let logs: [Date: DayLog?]
        let profile: CycleProfile?
    }

    static func capture(around day: Date) -> Snapshot {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        var logs: [Date: DayLog?] = [:]
        for offset in -40...5 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            logs[date] = .some(DayLogStore.load(for: date))
        }
        return Snapshot(logs: logs, profile: CycleProfile.load())
    }

    static func restore(_ snapshot: Snapshot) {
        for (date, log) in snapshot.logs {
            if let log { DayLogStore.save(log) } else { DayLogStore.remove(for: date) }
        }
        snapshot.profile?.save()
    }

    /// Runs an edit, tells every screen, and offers to undo it.
    static func perform(_ message: String, around day: Date, _ edit: () -> Void) {
        let before = capture(around: day)
        edit()
        changed()
        UndoCenter.shared.show(message) {
            restore(before)
            changed()
        }
    }

    static func changed() {
        NotificationCenter.default.post(name: .clutchHistoryChanged, object: nil)
    }

    // MARK: Building blocks (no undo, no notice)

    /// A period starts this day.
    static func markStart(_ date: Date) {
        let day = Calendar.current.startOfDay(for: date)
        var log = DayLogStore.loadOrCreate(for: day)
        log.periodStarted = true
        log.periodEnded = false
        if log.flow == nil || log.flow == .noFlow { log.flow = .medium }
        DayLogStore.save(log)
        var profile = CycleProfile.load() ?? CycleProfile()
        if day >= (profile.lastPeriodStart.map { Calendar.current.startOfDay(for: $0) } ?? .distantPast) {
            profile.lastPeriodStart = day
            profile.save()
        }
    }

    /// The period is over by this day: this day and after don't count.
    static func markEnd(_ date: Date) {
        var log = DayLogStore.loadOrCreate(for: Calendar.current.startOfDay(for: date))
        log.periodEnded = true
        log.flow = .noFlow
        DayLogStore.save(log)
    }

    /// This day wasn't a period start after all.
    static func clearStart(_ date: Date, otherStarts: [Date]) {
        let calendar = Calendar.current
        if var log = DayLogStore.load(for: date) {
            log.periodStarted = false
            log.flow = .noFlow
            DayLogStore.save(log)
        }
        var profile = CycleProfile.load() ?? CycleProfile()
        if let last = profile.lastPeriodStart, calendar.isDate(last, inSameDayAs: date) {
            profile.lastPeriodStart = otherStarts.last { !calendar.isDate($0, inSameDayAs: date) && $0 < date }
            profile.save()
        }
    }

    static func setFlow(_ flow: Flow, on date: Date) {
        var log = DayLogStore.loadOrCreate(for: Calendar.current.startOfDay(for: date))
        log.flow = flow
        if flow.isBleeding { log.periodEnded = false }
        DayLogStore.save(log)
    }

    // MARK: Common moves

    static func label(_ date: Date) -> String {
        Calendar.current.isDateInToday(date) ? "today"
            : Calendar.current.isDateInYesterday(date) ? "yesterday"
            : date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// "My period started" on a day: today, or one she picks.
    static func start(on date: Date) {
        perform("Period started \(label(date))", around: date) { markStart(date) }
    }

    /// Her last day was the day before `firstDayWithout`.
    static func end(firstDayWithout date: Date) {
        let lastDay = Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date
        perform("Period ended \(label(lastDay))", around: date) { markEnd(date) }
    }

    /// "Not actually my period": the current period's start goes.
    static func cancelPeriod(startedOn start: Date, engine: CycleEngine) {
        perform("Period removed", around: start) {
            clearStart(start, otherStarts: engine.periodStarts)
            // Clear the flow logged since that start, too.
            var day = Calendar.current.startOfDay(for: start)
            let today = Calendar.current.startOfDay(for: .now)
            while day <= today {
                if var log = DayLogStore.load(for: day), log.flow?.isBleeding == true {
                    log.flow = .noFlow
                    DayLogStore.save(log)
                }
                day = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? today.addingTimeInterval(86_400)
            }
        }
    }

    /// Moves the current period's start to another day.
    static func moveStart(from old: Date, to new: Date, engine: CycleEngine) {
        perform("Period now starts \(label(new))", around: min(old, new)) {
            if var log = DayLogStore.load(for: old) {
                log.periodStarted = false
                DayLogStore.save(log)
            }
            markStart(new)
            var profile = CycleProfile.load() ?? CycleProfile()
            profile.lastPeriodStart = Calendar.current.startOfDay(for: new)
            profile.save()
        }
    }

    // MARK: From the widget

    /// "Period started" taps on the widget wait in the App Group until the
    /// app next opens; they're applied here, with the usual undo.
    static func applyWidgetRequests() {
        let requested = PeriodRequests.take()
        guard let day = requested.max() else { return }
        let engine = CycleEngine(logs: DayLogStore.allLogs(), profile: CycleProfile.load() ?? CycleProfile())
        guard !engine.isOnPeriod(day) else { return }
        perform("Logged from your widget: period started \(label(day))", around: day) { markStart(day) }
    }
}

/// The "Undo" bar after a period edit. One at a time; it goes after a few
/// seconds.
@MainActor
final class UndoCenter: ObservableObject {
    static let shared = UndoCenter()

    struct Item: Identifiable {
        let id = UUID()
        let message: String
        let symbol: String
        let undo: () -> Void
    }

    @Published private(set) var item: Item?

    func show(_ message: String, symbol: String = "drop.fill", undo: @escaping () -> Void) {
        let item = Item(message: message, symbol: symbol, undo: undo)
        self.item = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
            if self?.item?.id == item.id { self?.item = nil }
        }
    }

    func undo() {
        item?.undo()
        item = nil
    }

    func dismiss() { item = nil }
}

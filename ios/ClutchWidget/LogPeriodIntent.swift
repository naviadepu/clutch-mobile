import AppIntents
import WidgetKit

/// The widget's "Period started" button. Saves the day for the app to
/// apply, and shows it on the cloud straight away.
struct LogPeriodStartIntent: AppIntent {
    static var title: LocalizedStringResource = "Log period started"
    static var description = IntentDescription("Marks today as the first day of your period.")

    func perform() async throws -> some IntentResult {
        let today = Date.now
        PeriodRequests.add(today)
        var snapshot = CycleSnapshot.load()
        let key = CycleSnapshot.dayKey(for: today)
        snapshot.days[key] = CycleDayState(kind: .period, cycleDay: 1, daysUntilPeriod: nil)
        snapshot.offersPeriodStart.remove(key)
        snapshot.startRing(on: today)
        snapshot.save()
        WidgetCenter.shared.reloadTimelines(ofKind: ClutchShared.ringKind)
        return .result()
    }
}

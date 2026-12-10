import Foundation

/// "Period started" taps from the widget. The widget can't write her logs
/// (they live in the app), so it leaves the day here in the App Group and
/// the app applies it the next time it opens.
enum PeriodRequests {
    private static let key = "period.requests"

    static func add(_ date: Date, defaults: UserDefaults = ClutchShared.defaults) {
        var days = defaults.array(forKey: key) as? [Double] ?? []
        days.append(Calendar.current.startOfDay(for: date).timeIntervalSince1970)
        defaults.set(days, forKey: key)
    }

    /// Pending days, cleared once read.
    static func take(defaults: UserDefaults = ClutchShared.defaults) -> [Date] {
        let days = defaults.array(forKey: key) as? [Double] ?? []
        defaults.removeObject(forKey: key)
        return days.map(Date.init(timeIntervalSince1970:))
    }

    static func hasPending(on date: Date, defaults: UserDefaults = ClutchShared.defaults) -> Bool {
        let day = Calendar.current.startOfDay(for: date).timeIntervalSince1970
        return (defaults.array(forKey: key) as? [Double] ?? []).contains(day)
    }
}

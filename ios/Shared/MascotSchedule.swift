import Foundation

// Shared by the app and the widget. The app works out where she is in her
// cycle and writes a small snapshot to the App Group; the widget reads it
// and picks what the cloud is doing at each hour.

enum ClutchShared {
    static let appGroup = "group.com.love.clutch"
    static let widgetKind = "CloudWidget"
    static let ringKind = "CycleCloudWidget"

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }
}

/// How one day sits in her cycle, as far as the cloud cares.
struct CycleDayState: Codable, Equatable {
    enum Kind: String, Codable {
        case period, hard, beforePeriod, normal
    }

    var kind: Kind
    var cycleDay: Int?
    /// Days until the next period starts; nil when unknown or late.
    var daysUntilPeriod: Int?
}

/// What the app last knew, keyed by `yyyy-MM-dd`, from today forward.
struct CycleSnapshot: Codable, Equatable {
    var days: [String: CycleDayState] = [:]
    /// Days she has finished logging; the cloud gets a flower on those.
    var loggedDays: Set<String> = []
    /// Days with anything logged at all, check-in finished or not.
    var touchedDays: Set<String> = []
    /// Mood (1–5) she logged each day, so the cloud can react to it.
    var moods: [String: Int] = [:]
    /// Days her period is due or late and not logged yet: the widget shows
    /// its "Period started" button on those.
    var offersPeriodStart: Set<String> = []
    /// What the ring widget shows each day, in the app's own words.
    var ring: [String: RingDay] = [:]

    private static let key = "cloud.snapshot"

    init() {}

    /// Older snapshots don't have every field yet.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = try c.decodeIfPresent([String: CycleDayState].self, forKey: .days) ?? [:]
        loggedDays = try c.decodeIfPresent(Set<String>.self, forKey: .loggedDays) ?? []
        touchedDays = try c.decodeIfPresent(Set<String>.self, forKey: .touchedDays) ?? loggedDays
        moods = try c.decodeIfPresent([String: Int].self, forKey: .moods) ?? [:]
        offersPeriodStart = try c.decodeIfPresent(Set<String>.self, forKey: .offersPeriodStart) ?? []
        ring = try c.decodeIfPresent([String: RingDay].self, forKey: .ring) ?? [:]
    }

    static func load(from defaults: UserDefaults = ClutchShared.defaults) -> CycleSnapshot {
        guard let data = defaults.data(forKey: key),
              let snapshot = try? JSONDecoder().decode(CycleSnapshot.self, from: data) else { return CycleSnapshot() }
        return snapshot
    }

    func save(to defaults: UserDefaults = ClutchShared.defaults) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.key)
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func state(on date: Date) -> CycleDayState {
        days[Self.dayKey(for: date)] ?? CycleDayState(kind: .normal)
    }

    func logged(on date: Date) -> Bool { loggedDays.contains(Self.dayKey(for: date)) }

    func mood(on date: Date) -> Int? { moods[Self.dayKey(for: date)] }
}

/// Everything the cloud can be caught doing.
enum MascotScene: String, CaseIterable, Identifiable {
    // An ordinary day, by the clock.
    case breakfast, walk, picnic, study, gaming, fetch, guitar, dinner, skincare, bath, journal, sleep
    // Days her cycle makes heavier.
    case packing, cozyTea, hotWaterNap, cuddle, drizzle
    // Evening, and she hasn't checked in.
    case waiting

    var id: String { rawValue }

    /// White words on the darker scenes.
    var isDark: Bool { sky == .night || self == .gaming }

    enum Sky { case dawn, day, dusk, night }

    var sky: Sky {
        switch self {
        case .breakfast, .packing, .cozyTea: .dawn
        case .walk, .picnic, .study, .gaming, .hotWaterNap, .drizzle: .day
        case .fetch, .guitar, .dinner, .cuddle, .skincare, .bath, .waiting: .dusk
        case .journal, .sleep: .night
        }
    }

    /// The default line under the cloud. Cycle scenes get a cycle-aware
    /// line from `MascotMoment` instead.
    var line: String {
        switch self {
        case .breakfast: "Pancakes with the pup."
        case .walk: "Off to the park."
        case .picnic: "Watermelon break."
        case .study: "Matcha and focus."
        case .fetch: "Fetch time!"
        case .dinner: "Ramen for two."
        case .gaming: "One more level."
        case .guitar: "A song by the fire."
        case .skincare: "Spa night with pup."
        case .bath: "Bubble bath time."
        case .journal: "Winding down. Join me?"
        case .sleep: "Zzz\u{2026}"
        case .packing: "Packing pads, just in case."
        case .cozyTea: "Tea in the fort."
        case .hotWaterNap: "Napping with my bear."
        case .cuddle: "Pup cuddles tonight."
        case .drizzle: "Rainy day. That's okay."
        case .waiting: "How was your day?"
        }
    }
}

/// The cloud at one moment: the scene, the words, and when it changes.
struct MascotMoment: Equatable {
    var scene: MascotScene
    var line: String
    /// Small text above the line: "Day 24 · period in 4 days".
    var caption: String?
    var hasFlower: Bool
    /// She said today was good or great: little sparkles round the cloud.
    var sparkle = false
    /// Where a tap on the widget should take her (a `clutch://` host).
    var route: String {
        switch scene {
        case .drizzle, .cozyTea, .cuddle, .hotWaterNap: "wind-down"
        case .journal: "journal"
        case .skincare, .bath: "wind-down"
        case .packing: "request"
        default: "today"
        }
    }

    /// The hours each ordinary scene starts at, in order, with what she
    /// might be doing: a different one each day. Sleep wraps past midnight
    /// to 6am.
    static let slots: [(hour: Int, scenes: [MascotScene])] = [
        (6, [.breakfast]), (9, [.walk]), (12, [.picnic]), (14, [.study, .gaming]),
        (17, [.fetch, .guitar]), (19, [.dinner]), (21, [.skincare, .bath, .journal]), (23, [.sleep]),
    ]

    /// When the cloud starts to wonder how her day went.
    static let waitingHour = 20

    static func usualScene(at date: Date, calendar: Calendar = .current) -> MascotScene {
        let hour = calendar.component(.hour, from: date)
        guard let scenes = slots.last(where: { $0.hour <= hour })?.scenes else { return .sleep }
        return scenes[(calendar.ordinality(of: .day, in: .era, for: date) ?? 0) % scenes.count]
    }

    static func make(at date: Date, snapshot: CycleSnapshot, calendar: Calendar = .current) -> MascotMoment {
        let state = snapshot.state(on: date)
        let mood = snapshot.mood(on: date)
        let base = usualScene(at: date, calendar: calendar)
        // A low mood day gets the same gentle scenes as a usual hard day.
        let kind = state.kind == .normal && (mood ?? 3) <= 2 ? .hard : state.kind
        let key = CycleSnapshot.dayKey(for: date, calendar: calendar)
        // Only once the app knows her, and never after she's logged anything.
        let waiting = !snapshot.days.isEmpty && !snapshot.touchedDays.contains(key) && !snapshot.loggedDays.contains(key)
            && calendar.component(.hour, from: date) >= waitingHour
        if waiting, base != .sleep {
            // Missing a day on a hard one is nothing to be sad about.
            let gentle = kind == .period || kind == .hard
            return MascotMoment(
                scene: gentle ? .cuddle : .waiting,
                line: gentle ? "No rush. I'm here when you're ready." : MascotScene.waiting.line,
                caption: caption(for: state), hasFlower: false)
        }
        let scene = scene(for: base, state: kind)
        var line = line(for: scene, state: CycleDayState(kind: kind, cycleDay: state.cycleDay, daysUntilPeriod: state.daysUntilPeriod))
        if state.kind == .normal, let mood, mood <= 2, !evening.contains(scene) {
            line = "Rough day. I'm right here with you."
        }
        return MascotMoment(
            scene: scene,
            line: line,
            caption: caption(for: state),
            hasFlower: snapshot.logged(on: date),
            sparkle: (mood ?? 0) >= 4 && scene != .sleep
        )
    }

    /// The times today and tomorrow when the scene changes, for the widget
    /// timeline.
    static func changeTimes(from date: Date, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: date)
        return (0...1).flatMap { dayOffset -> [Date] in
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: today) else { return [] }
            return (slots.map(\.hour) + [waitingHour]).sorted().compactMap { calendar.date(bySettingHour: $0, minute: 0, second: 0, of: day) }
        }
        .filter { $0 > date }
    }

    /// Looking after herself before bed, whatever the day was like.
    private static let evening: Set<MascotScene> = [.skincare, .bath, .journal, .sleep]

    private static func scene(for base: MascotScene, state: CycleDayState.Kind) -> MascotScene {
        // The evening wind-down and sleep stay the same every day.
        guard !evening.contains(base) else { return base }
        switch state {
        case .normal:
            return base
        case .beforePeriod:
            return base == .walk ? .packing : base
        case .period:
            switch base {
            case .breakfast, .walk: return .cozyTea
            case .picnic, .study, .gaming: return .hotWaterNap
            default: return .cuddle
            }
        case .hard:
            switch base {
            case .breakfast: return .cozyTea
            case .walk, .picnic, .study, .gaming: return .drizzle
            default: return .cuddle
            }
        }
    }

    private static func line(for scene: MascotScene, state: CycleDayState) -> String {
        switch (scene, state.kind) {
        case (.packing, _):
            if let days = state.daysUntilPeriod {
                return days == 1 ? "Period likely tomorrow. Pads packed." : "Period in \(days) days. Pads packed."
            }
            return scene.line
        case (.cozyTea, .period), (.hotWaterNap, .period), (.cuddle, .period):
            let day = state.cycleDay.map { "Day \($0). " } ?? ""
            return day + ["Taking it slow together.", "Warm and resting.", "Be gentle with yourself."][scene == .cozyTea ? 0 : scene == .hotWaterNap ? 1 : 2]
        case (.drizzle, _), (.cozyTea, .hard), (.cuddle, .hard):
            return scene == .drizzle
                ? "Heavier days are normal right now. It passes."
                : "This stretch is usually rough. Tap if you need me."
        default:
            return scene.line
        }
    }

    private static func caption(for state: CycleDayState) -> String? {
        var parts: [String] = []
        if let day = state.cycleDay { parts.append("Day \(day)") }
        if state.kind != .period, let days = state.daysUntilPeriod {
            parts.append(days == 1 ? "period tomorrow" : "period in \(days) days")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{b7} ")
    }
}

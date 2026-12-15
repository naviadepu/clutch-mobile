import Foundation

/// One day of the ring widget. The app writes these words; the widget only
/// draws them.
struct RingDay: Codable, Equatable {
    struct Arc: Codable, Equatable {
        var phase: String
        var start: Double
        var end: Double
    }

    /// "Luteal", "Maybe late", "Day 12".
    var name: String
    /// "Day 26 · estimated".
    var detail: String?
    var face: String
    /// Empty on hormonal birth control, when the phases don't apply.
    var arcs: [Arc]
    /// The phase lifted out of the ring.
    var lit: String?
    /// Where today sits, as a share of the circle.
    var bead: Double?
    var cycleDay: Int?
    /// "Dec 18 to 20". Always an estimate.
    var next: String?
    /// Why no phase is named, when it isn't.
    var note: String?

    /// Before the app has ever written one, or weeks after it last did.
    static let unknown = RingDay(
        name: "Your cycle", detail: nil, face: "happy",
        arcs: ["period", "follicular", "ovulation", "luteal"].enumerated().map { Arc(phase: $1, start: Double($0) / 4, end: Double($0 + 1) / 4) },
        note: "Open Clutch to catch up")

    /// For the widget picker.
    static let sample = RingDay(
        name: "Follicular", detail: "Day 9 \u{00B7} estimated", face: "sprouting",
        arcs: [Arc(phase: "period", start: 0, end: 5.0 / 28), Arc(phase: "follicular", start: 5.0 / 28, end: 11.0 / 28),
               Arc(phase: "ovulation", start: 11.0 / 28, end: 15.0 / 28), Arc(phase: "luteal", start: 15.0 / 28, end: 1)],
        lit: "follicular", bead: 8.5 / 28, cycleDay: 9, next: "in about 20 days")
}

extension CycleSnapshot {
    func ringDay(on date: Date) -> RingDay { ring[Self.dayKey(for: date)] ?? .unknown }

    /// She tapped "My period started" on a widget, and the app hasn't
    /// opened to work out the rest: today is logged, the next few days are
    /// estimates, and later ones wait for the app.
    mutating func startRing(on date: Date, calendar: Calendar = .current) {
        let arcs = ringDay(on: date).arcs
        ring = [:]
        for offset in 0..<4 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: date) else { continue }
            let number = offset + 1
            ring[Self.dayKey(for: day, calendar: calendar)] = RingDay(
                name: "Menstrual", detail: "Day \(number) \u{00B7} \(offset == 0 ? "logged" : "estimated")", face: "cozy",
                arcs: arcs, lit: arcs.isEmpty ? nil : "period",
                bead: arcs.first.map { min((Double(number) - 0.5) / 28, $0.end) }, cycleDay: number)
        }
    }
}

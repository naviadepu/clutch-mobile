import Foundation

// What the ring says, worked out once for the cycle page, home and the
// widget, so they never disagree.

/// One phase's stretch of the ring, as shares of the circle.
struct RingSlice: Identifiable {
    let phase: CycleEngine.Phase
    let start: Double
    let end: Double
    var id: CycleEngine.Phase { phase }
}

extension CycleStatus {
    var ringName: String {
        if let phase { return phase.shortName }
        if case .late = kind { return "Maybe late" }
        return cycleDay.map { "Day \($0)" } ?? "Your cycle"
    }

    /// The short name drops "Estimated" from ovulation, so the tag says it.
    var ringTag: String? { phase == .ovulation ? "Estimated" : CycleStatusCopy.badge(self) }

    /// "Day 4 · estimated" under the phase.
    var ringDetail: String? {
        let day = cycleDay.map { "Day \($0)" }
        let parts = [day == ringName ? nil : day, ringTag?.lowercased()].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    var ringFace: FuzzyCloud.Face {
        if let phase { return phase.cloud }
        if case .late = kind { return .anxious }
        return .happy
    }
}

extension CycleEngine {
    func showsRingProgress(_ status: CycleStatus) -> Bool { knowsCycleLength && status.window != nil }

    /// Her own phase lengths when they're known, otherwise four even parts.
    func ringSlices(_ status: CycleStatus) -> [RingSlice] {
        guard showsRingProgress(status), phaseBlocker == nil else {
            return Phase.allCases.enumerated().map { RingSlice(phase: $1, start: Double($0) / 4, end: Double($0 + 1) / 4) }
        }
        let length = Double(max(phaseSpans.last?.lastDay ?? 28, 1))
        return phaseSpans.map { RingSlice(phase: $0.phase, start: Double($0.firstDay - 1) / length, end: Double($0.lastDay) / length) }
    }

    /// The same ring as a small record the widget can draw.
    func ringDay(on date: Date) -> RingDay {
        let status = status(on: date)
        let length = Double(max(phaseSpans.last?.lastDay ?? 28, 1))
        var note: String?
        if case .unavailable = status.kind { note = CycleStatusCopy.explanation(status, engine: self) }
        return RingDay(
            name: status.ringName,
            detail: status.ringDetail,
            face: status.ringFace.rawValue,
            arcs: usesHormonalBirthControl ? [] : ringSlices(status).map { .init(phase: $0.phase.rawValue, start: $0.start, end: $0.end) },
            lit: status.phase?.rawValue,
            bead: showsRingProgress(status) ? status.cycleDay.map { min(Double($0) - 0.5, length - 0.5) / length } : nil,
            cycleDay: status.cycleDay,
            next: CycleStatusCopy.window(status, engine: self, on: date),
            note: note
        )
    }
}

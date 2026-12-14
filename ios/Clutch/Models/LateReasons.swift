import Foundation

/// Why a period might be late: what her own logs say first, then the common
/// causes on the NHS page. Never a guess at which one it is.
struct LateReason: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    /// True when this comes from something she logged.
    var isHers = false
}

extension CycleEngine {
    func lateReasons(on date: Date) -> [LateReason] {
        guard case .late = status(on: date).kind, let start = cycleStart(for: date) else { return [] }
        var reasons: [LateReason] = []

        if let variation = recentVariation, variation > 0 {
            reasons.append(LateReason(
                id: "estimate", title: "Your cycle may just be longer this time",
                detail: "Your recent cycles differed by up to \(variation) day\(variation == 1 ? "" : "s").",
                symbol: "calendar", isHers: true))
        } else if plausibleCycles.isEmpty {
            reasons.append(LateReason(
                id: "estimate", title: "The estimate may be off",
                detail: "It's from the cycle length you gave, not from logged cycles yet.",
                symbol: "calendar"))
        } else {
            reasons.append(LateReason(
                id: "estimate", title: "Your cycle may just be longer this time",
                detail: "The gap between periods can vary.", symbol: "calendar"))
        }

        let stressed = (0...max(0, days(from: start, to: date))).filter { log(on: day($0, from: start))?.said("stressed") == true }.count
        reasons.append(LateReason(
            id: "stress", title: "Stress",
            detail: stressed > 0 ? "You logged feeling stressed on \(stressed) day\(stressed == 1 ? "" : "s") this cycle." : "One of the common reasons for a late period.",
            symbol: "tornado", isHers: stressed > 0))
        reasons.append(LateReason(
            id: "pregnancy", title: "Pregnancy",
            detail: "If that's possible, tests are most reliable from the first day of a missed period.",
            symbol: "testtube.2"))
        reasons.append(LateReason(
            id: "body", title: "Lots of exercise or sudden weight loss",
            detail: "Either one can make a period late.", symbol: "figure.run"))
        reasons.append(LateReason(
            id: "health", title: "Something else in your body",
            detail: "Like PCOS (now also called PMOS), a thyroid problem, breastfeeding, or perimenopause, usually from 45 to 55.",
            symbol: "stethoscope"))
        return reasons.filter(\.isHers) + reasons.filter { !$0.isHers }
    }
}

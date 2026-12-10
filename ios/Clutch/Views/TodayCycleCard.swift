import SwiftUI

/// What the phase colors and icons mean, so the strip and the wheel read
/// without guessing.
struct PhaseLegend: View {
    var current: CycleEngine.Phase?

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 8) {
            ForEach(CycleEngine.Phase.allCases, id: \.self) { phase in
                HStack(spacing: 7) {
                    Image(systemName: phase.symbol)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(phase.tint, in: Circle())
                    VStack(alignment: .leading, spacing: 0) {
                        Text(phase.title)
                            .font(.custom(phase == current ? "DMSans-Regular" : "DMSans-Light", size: 12))
                            .foregroundStyle(Color.cardInk)
                        Text(phase.meaning)
                            .font(.custom("DMSans-Light", size: 10))
                            .foregroundStyle(Color.cardSoft)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

extension CycleEngine.Phase {
    /// The plain-words meaning under each phase in the legend.
    var meaning: String {
        switch self {
        case .period: "bleeding days"
        case .rising: "energy builds"
        case .strongest: "around ovulation"
        case .windingDown: "before your period"
        }
    }
}

/// Today at a glance: the phase big, how far into it she is, and three
/// numbers (days left in the phase, to ovulation, to her period). No
/// paragraphs.
struct TodayCycleSection: View {
    let data: DetailsData

    init(data: DetailsData, startsExpanded: Bool = false) {
        self.data = data
    }

    private var engine: CycleEngine { data.engine }
    private var today: Date { Calendar.current.startOfDay(for: data.date) }

    private var onHormonalBirthControl: Bool {
        switch data.profile.birthControl?.effective {
        case .pillPatchOrRing, .hormonalIUD, .implantOrShot: true
        default: false
        }
    }

    var body: some View {
        if let phase = data.phase {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Image(systemName: phase.symbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 54, height: 54)
                        .background(phase.tint, in: Circle())
                        .shadow(color: phase.tint.opacity(0.5), radius: 8, y: 4)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(phase.title)
                            .font(.custom("InterTight-SemiBold", size: 26))
                            .tracking(-0.8)
                            .foregroundStyle(Color.cardInk)
                        Text(subtitle(phase))
                            .font(.custom("DMSans-Light", size: 13))
                            .foregroundStyle(Color.cardSoft)
                    }
                    Spacer(minLength: 0)
                }

                if let progress = phaseProgress(phase) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(phase.tint.opacity(0.25))
                            Capsule().fill(phase.tint).frame(width: max(8, geo.size.width * progress))
                        }
                    }
                    .frame(height: 8)
                    .accessibilityHidden(true)
                }

                HStack(spacing: 8) {
                    if let left = daysLeftInPhase(phase) {
                        tile(phase.symbol, phase.tint, left.value, left.label)
                    }
                    if onHormonalBirthControl {
                        tile("pills.fill", CycleEngine.Phase.windingDown.tint, "\u{2014}", "on birth control")
                    } else if let ovulation {
                        tile("sun.max.fill", CycleEngine.Phase.strongest.tint, ovulation.value, ovulation.label)
                    }
                    if let next = nextPeriod {
                        tile("drop.fill", CycleEngine.Phase.period.tint, next.value, next.label)
                    }
                }

                Text("Estimates, not birth control")
                    .font(.custom("DMSans-Light", size: 10))
                    .foregroundStyle(Color.cardSoft)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func subtitle(_ phase: CycleEngine.Phase) -> String {
        if let periodDay = engine.periodDay(for: data.date) { return "Day \(periodDay) of your period" }
        if let cycleDay = engine.cycleDay(for: data.date) { return "Day \(cycleDay) \u{00B7} \(phase.meaning)" }
        return phase.meaning
    }

    private func tile(_ symbol: String, _ tint: Color, _ value: String, _ label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(tint, in: Circle())
            Text(value)
                .font(.custom("InterTight-SemiBold", size: 22))
                .foregroundStyle(Color.cardInk)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.custom("DMSans-Light", size: 11))
                .foregroundStyle(Color.cardSoft)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .background(Color.white.opacity(0.6), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: Numbers

    /// How far through this phase today is, 0…1.
    private func phaseProgress(_ phase: CycleEngine.Phase) -> Double? {
        if let periodDay = engine.periodDay(for: data.date) {
            return min(1, Double(periodDay) / Double(max(engine.usualPeriodLength, 1)))
        }
        guard let cycleDay = engine.cycleDay(for: data.date),
              let span = engine.phaseSpans.first(where: { $0.phase == phase }) else { return nil }
        let length = max(span.lastDay - span.firstDay + 1, 1)
        return min(1, max(0, Double(cycleDay - span.firstDay + 1) / Double(length)))
    }

    private func daysLeftInPhase(_ phase: CycleEngine.Phase) -> (value: String, label: String)? {
        let left: Int
        if let periodDay = engine.periodDay(for: data.date) {
            left = engine.usualPeriodLength - periodDay
        } else if let cycleDay = engine.cycleDay(for: data.date),
                  let span = engine.phaseSpans.first(where: { $0.phase == phase }) {
            left = span.lastDay - cycleDay
        } else {
            return nil
        }
        if left <= 0 { return ("Last", "day of this phase") }
        return ("\(left)", left == 1 ? "day left" : "days left")
    }

    /// About 14 days before the likely next period.
    private var ovulation: (value: String, label: String)? {
        guard let window = engine.nextPeriodWindow(after: data.date), !window.isLate else { return nil }
        let date = engine.day(-14, from: window.likely)
        let days = engine.days(from: today, to: date)
        switch days {
        case 0: return ("Today", "ovulation likely")
        case 1...: return ("\(days)", days == 1 ? "day to ovulation" : "days to ovulation")
        default: return (date.formatted(.dateTime.month(.abbreviated).day()), "ovulated around")
        }
    }

    private var nextPeriod: (value: String, label: String)? {
        guard let window = engine.nextPeriodWindow(after: data.date) else { return nil }
        if window.isLate { return ("Soon", "period due") }
        let days = engine.days(from: today, to: window.likely)
        return days > 0 ? ("\(days)", days == 1 ? "day to period" : "days to period") : ("Today", "period likely")
    }
}

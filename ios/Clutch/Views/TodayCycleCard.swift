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

/// Today, explained: the phase and day up top, tap for what's going on,
/// how long this phase lasts, when ovulation and the next period are likely.
struct TodayCycleSection: View {
    let data: DetailsData
    @State private var expanded: Bool

    init(data: DetailsData, startsExpanded: Bool = false) {
        self.data = data
        _expanded = State(initialValue: startsExpanded)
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
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { expanded.toggle() }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: phase.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(phase.tint, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("TODAY \u{00B7} \(data.dayLabel.uppercased())").detailsLabel()
                            Text(InsightCopy.phaseNote(engine: engine, on: data.date))
                                .font(.custom("DMSans-Regular", size: 14))
                                .foregroundStyle(Color.cardInk)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.cardSoft)
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(expanded ? "Shows less" : "Shows what today means")

                if expanded {
                    Text(InsightCopy.hormoneNote(for: phase)).detailsBody()
                    VStack(spacing: 8) {
                        if let left = daysLeftInPhase(phase) {
                            fact(phase.symbol, phase.tint, "\(phase.title) phase", left)
                        }
                        if onHormonalBirthControl {
                            fact("pills", Color(hex: 0xD9C8EE), "Ovulation", "Hormonal birth control usually stops it, so phases are a rough guide")
                        } else if let ovulation = ovulationText {
                            fact("sun.max.fill", CycleEngine.Phase.strongest.tint, "Ovulation", ovulation)
                        }
                        if let next = nextPeriodText {
                            fact("drop.fill", CycleEngine.Phase.period.tint, "Next period", next)
                        }
                    }
                    Text("Estimates from your logs. Not a form of birth control.")
                        .font(.custom("DMSans-Light", size: 11))
                        .foregroundStyle(Color.cardSoft)
                }
            }
            .padding(14)
            .background(Color.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func fact(_ symbol: String, _ tint: Color, _ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(tint, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.custom("DMSans-Regular", size: 13)).foregroundStyle(Color.cardInk)
                Text(value).font(.custom("DMSans-Light", size: 13)).foregroundStyle(Color.cardSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Numbers

    private func daysLeftInPhase(_ phase: CycleEngine.Phase) -> String? {
        let left: Int
        if let periodDay = engine.periodDay(for: data.date) {
            left = engine.usualPeriodLength - periodDay
        } else if let cycleDay = engine.cycleDay(for: data.date),
                  let span = engine.phaseSpans.first(where: { $0.phase == phase }) {
            left = span.lastDay - cycleDay
        } else {
            return nil
        }
        if left <= 0 { return "Usually ends about today" }
        return left == 1 ? "About 1 more day" : "About \(left) more days"
    }

    /// About 14 days before the likely next period.
    private var ovulationText: String? {
        guard let window = engine.nextPeriodWindow(after: data.date), !window.isLate else { return nil }
        let ovulation = engine.day(-14, from: window.likely)
        let days = engine.days(from: today, to: ovulation)
        let date = ovulation.formatted(.dateTime.month(.abbreviated).day())
        switch days {
        case 0: return "Likely around today"
        case 1: return "Likely tomorrow, around \(date)"
        case 2...: return "Likely around \(date), in \(days) days"
        default: return "Likely passed, around \(date)"
        }
    }

    private var nextPeriodText: String? {
        guard let window = engine.nextPeriodWindow(after: data.date) else { return nil }
        if window.isLate { return "Any day now" }
        let days = engine.days(from: today, to: window.likely)
        let range = DetailsData.range(window.earliest, window.latest)
        return days > 0 ? "\(range), in about \(days) days" : range
    }
}

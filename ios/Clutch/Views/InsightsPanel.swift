import SwiftUI

/// "Your patterns" on the cycle page: a few things that keep happening in
/// her own logs, each with dots for how often. Before there's enough, it
/// says what's still needed instead of guessing.
struct InsightsPanel: View {
    let engine: CycleEngine
    let date: Date

    @State private var showDetails = false

    var body: some View {
        let patterns = PersonalInsights(engine: engine, date: date)
        let insights = patterns.all()

        GlassPanel {
            Text("Your patterns")
                .font(CycleType.strong(17))
                .accessibilityAddTraits(.isHeader)
            ForEach(insights) { row($0) }
            // Her cycle length alone isn't getting to know her.
            if insights.allSatisfy({ $0.kind == .length }) {
                learning(patterns)
            } else {
                Text("From your own logs. Patterns, not a diagnosis.")
                    .font(CycleType.text(12))
                    .foregroundStyle(Color.cardSoft)
            }
            Button { showDetails = true } label: {
                HStack(spacing: 4) {
                    Text("Full details").font(CycleType.strong(14))
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(Color.rose)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(Color.cardInk)
        .sheet(isPresented: $showDetails) { DetailsView() }
    }

    private func row(_ insight: PersonalInsight) -> some View {
        HStack(alignment: .top, spacing: 14) {
            picture(insight)
            VStack(alignment: .leading, spacing: 4) {
                Text(insight.title).font(CycleType.strong(16))
                Text(insight.detail).font(CycleType.text(13)).foregroundStyle(Color.cardSoft)
                if insight.outOf > 0 {
                    HStack(spacing: 7) {
                        if insight.outOf <= 8 { Dots(filled: insight.times, total: insight.outOf, color: insight.color) }
                        Text("\(insight.times) of \(insight.outOf) \(insight.unit)").font(CycleType.text(12))
                    }
                    .padding(.top, 1)
                }
                if let next = insight.next {
                    Label("\(next), estimated", systemImage: "calendar")
                        .font(CycleType.strong(12))
                        .foregroundStyle(Color.rose)
                        .padding(.top, 1)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func picture(_ insight: PersonalInsight) -> some View {
        if insight.weeks.count == 4 {
            WeekBars(weeks: insight.weeks.map { $0 ?? 0 }).frame(width: 50, height: 50)
        } else {
            GlowDisc(symbol: insight.symbol, palette: insight.palette, size: 50,
                     photo: insight.subjects == [Helper.heatingPad.rawValue] ? "heating-pad-bear" : nil)
        }
    }

    private func learning(_ patterns: PersonalInsights) -> some View {
        HStack(spacing: 14) {
            FuzzyCloud(face: .focused).frame(width: 64)
            VStack(alignment: .leading, spacing: 6) {
                Text("Still getting to know you").font(CycleType.strong(16))
                Text("Check in most days and your patterns show up after 2 full cycles. Some come sooner.")
                    .font(CycleType.text(13))
                    .foregroundStyle(Color.cardSoft)
                HStack(spacing: 7) {
                    Dots(filled: patterns.cyclesLogged, total: PersonalInsights.cyclesNeeded, color: .rose)
                    Text(patterns.cyclesLogged < PersonalInsights.cyclesNeeded ? "\(patterns.cyclesLogged) of \(PersonalInsights.cyclesNeeded) cycles checked in" : "Nothing has repeated yet").font(CycleType.text(12))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// How often, at a glance.
private struct Dots: View {
    let filled: Int
    let total: Int
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { i in
                Circle()
                    .fill(i < filled ? color : .clear)
                    .overlay(Circle().strokeBorder(color, lineWidth: 1.2))
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Her average energy in the four weeks of a cycle, the best one lit.
private struct WeekBars: View {
    let weeks: [Double]

    var body: some View {
        let best = weeks.indices.max { weeks[$0] < weeks[$1] }
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(weeks.indices, id: \.self) { i in
                Capsule()
                    .fill(i == best ? Color(hex: 0xFF9A3D) : Color(hex: 0xFFC97F).opacity(0.55))
                    .frame(width: 8, height: max(8, 46 * weeks[i] / 5))
            }
        }
        .accessibilityHidden(true)
    }
}

private extension PersonalInsight {
    var symbol: String {
        switch kind {
        case .flag: "stethoscope"
        case .timing, .together: subjects.first.map(LogIcon.symptom) ?? "calendar"
        case .helper: subjects.first.flatMap(Helper.init(rawValue:)).map(LogIcon.helper) ?? "heart"
        case .energy: "bolt"
        case .sleep: "moon.zzz"
        case .movement: "figure.walk"
        case .length: "calendar"
        }
    }

    var palette: GlowPalette {
        switch kind {
        case .flag, .helper: .rose
        case .timing, .together: subjects.first.map(SymptomPicker.palette) ?? .violet
        case .energy: .amber
        case .sleep: .dusk
        case .movement: .aqua
        case .length: .violet
        }
    }

    var color: Color {
        switch kind {
        case .energy: Color(hex: 0xFF9A3D)
        case .sleep, .timing, .together: Color(hex: 0x8C6FE0)
        case .movement: Color(hex: 0x3FAFB4)
        default: .rose
        }
    }
}

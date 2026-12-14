import SwiftUI

// How every screen shows where she is in her cycle: the phase by name, a
// "Logged" or "Estimated" tag, and a progress bar. Color only supports the
// words; nothing has to be decoded from a symbol.

extension CycleEngine.Phase {
    /// Soft fills for arcs, bars and legend swatches.
    var tint: Color {
        switch self {
        case .period: Color(hex: 0xE9A6BC)
        case .follicular: Color(hex: 0xCAD5A6)
        case .ovulation: Color(hex: 0xF3D487)
        case .luteal: Color(hex: 0xD9C8EE)
        }
    }
}

/// "Logged" is a filled tag, "Estimated" a dashed outline, the same way the
/// calendar draws logged and estimated days.
struct StatusBadge: View {
    let title: String
    private var isLogged: Bool { title == "Logged" }

    var body: some View {
        Text(title)
            .font(.custom("DMSans-Regular", size: 11, relativeTo: .caption))
            .foregroundStyle(Color.cardInk)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(isLogged ? CycleEngine.Phase.period.tint : Color.white.opacity(0.6), in: Capsule())
            .overlay {
                if !isLogged {
                    Capsule().strokeBorder(Color.cardInk.opacity(0.45), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
                }
            }
            .fixedSize()
    }
}

/// Her cycle from day 1 to the next period: one soft segment per phase
/// with a marker on today. One plain track when phases can't be estimated.
struct CycleProgressBar: View {
    let engine: CycleEngine
    let status: CycleStatus
    var showsEnds = true

    private var length: Int { max(engine.phaseSpans.last?.lastDay ?? engine.predictedCycleLength, 1) }
    private var showsPhases: Bool { engine.phaseBlocker == nil && status.window != nil }

    var body: some View {
        // With no idea how long her cycle is, there's no progress to show.
        if let day = status.cycleDay, status.window != nil, engine.knowsCycleLength {
            VStack(spacing: 5) {
                GeometryReader { geo in
                    let unit = geo.size.width / CGFloat(length)
                    ZStack(alignment: .leading) {
                        if showsPhases {
                            HStack(spacing: 0) {
                                ForEach(engine.phaseSpans, id: \.phase) { span in
                                    Rectangle()
                                        .fill(span.phase.tint.opacity(status.phase == span.phase ? 1 : 0.5))
                                        .frame(width: unit * CGFloat(span.lastDay - span.firstDay + 1))
                                        .overlay(alignment: .trailing) { Color.cream.frame(width: 2) }
                                }
                            }
                            .clipShape(Capsule())
                        } else {
                            Capsule().fill(Color.cardInk.opacity(0.1))
                            Capsule().fill(CycleEngine.Phase.period.tint.opacity(0.7))
                                .frame(width: unit * CGFloat(min(engine.usualPeriodLength, length)))
                        }
                        Circle()
                            .fill(Color.cardInk)
                            .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
                            .frame(width: 18, height: 18)
                            .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
                            .offset(x: min(max((CGFloat(day) - 0.5) * unit - 9, 0), geo.size.width - 18))
                    }
                }
                .frame(height: 12)
                if showsEnds {
                    HStack {
                        Text("Day 1")
                        Spacer()
                        Text("About day \(length)")
                    }
                    .font(.custom("DMSans-Light", size: 11, relativeTo: .caption))
                    .foregroundStyle(Color.cardInk.opacity(0.75))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Day \(day) of about \(length)")
        }
    }
}

/// The phase and how Clutch knows.
struct CycleStatusHeader: View {
    let engine: CycleEngine
    let date: Date
    var titleSize: CGFloat = 26

    var body: some View {
        let status = engine.status(on: date)
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { title(status); badge(status) }
                VStack(alignment: .leading, spacing: 4) { title(status); badge(status) }
            }
            if let text = CycleStatusCopy.explanation(status, engine: engine) {
                Text(text)
                    .font(.custom("DMSans-Light", size: 14, relativeTo: .subheadline))
                    .foregroundStyle(Color.cardInk.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func title(_ status: CycleStatus) -> some View {
        Text(CycleStatusCopy.title(status))
            .font(.custom("InterTight-SemiBold", size: titleSize, relativeTo: .title2))
            .tracking(-0.8)
            .foregroundStyle(Color.cardInk)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func badge(_ status: CycleStatus) -> some View {
        if let badge = CycleStatusCopy.badge(status) { StatusBadge(title: badge) }
    }
}

/// Today in her cycle for the recap and details pages: the phase, the bar,
/// and her numbers big.
struct TodayCycleSection: View {
    let data: DetailsData

    @Environment(\.dynamicTypeSize) private var typeSize

    private var engine: CycleEngine { data.engine }

    var body: some View {
        let status = engine.status(on: data.date)
        VStack(alignment: .leading, spacing: 16) {
            CycleStatusHeader(engine: engine, date: data.date)
            CycleProgressBar(engine: engine, status: status)

            if let day = status.cycleDay {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
                layout {
                    tile("\(day)", "cycle day")
                    if let window = status.window {
                        let days = engine.days(from: data.date, to: window.likely)
                        if !window.isLate, days > 0 {
                            tile("~\(days)", days == 1 ? "day to period" : "days to period")
                        }
                        if let text = CycleStatusCopy.window(status, engine: engine, on: data.date) {
                            tile(text, "next period, estimated")
                        }
                    }
                }
                // Every tile as tall as the tallest.
                .fixedSize(horizontal: false, vertical: true)
            }

            if status.window != nil {
                EstimateNote()
                    .font(.custom("DMSans-Light", size: 12, relativeTo: .caption))
                    .foregroundStyle(Color.cardInk.opacity(0.75))
            }
        }
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.custom("InterTight-SemiBold", size: value.count > 4 ? 16 : 24, relativeTo: .title2))
                .foregroundStyle(Color.cardInk)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(minHeight: 30)
            Text(label)
                .font(.custom("DMSans-Light", size: 12, relativeTo: .caption))
                .foregroundStyle(Color.cardInk.opacity(0.75))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .background(Color.white.opacity(0.6), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Phase estimates must never be read as contraception advice.
struct EstimateNote: View {
    var body: some View {
        Text("Estimates only. Don't use them to prevent pregnancy.")
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A menu of birth control choices around any label. It decides whether
/// phases can be estimated at all, so every screen refreshes after it.
struct BirthControlMenu<Label: View>: View {
    let current: BirthControl?
    @ViewBuilder let label: Label

    var body: some View {
        Menu {
            Picker("Birth control", selection: Binding(get: { current }, set: save)) {
                ForEach(BirthControl.allCases) { Text($0.title).tag(Optional($0)) }
            }
        } label: { label }
        .buttonStyle(.plain)
    }

    private func save(_ choice: BirthControl?) {
        var profile = CycleProfile.load() ?? CycleProfile()
        profile.birthControl = choice
        let id = OneTimeQuestion.birthControl.id
        profile.oneTimeCards[id, default: OneTimeCardState()].answered = true
        profile.oneTimeCards[id, default: OneTimeCardState()].answeredOn = .now
        profile.save()
        NotificationCenter.default.post(name: .clutchHistoryChanged, object: nil)
    }
}

/// Home, before today's check-in: where she is, at a glance. Opens Cycle.
struct HomeStatusCard: View {
    let engine: CycleEngine
    let onTap: () -> Void

    var body: some View {
        let status = engine.status(on: .now)
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                CycleStatusHeader(engine: engine, date: .now, titleSize: 22)
                    .padding(.trailing, 64)
                CycleProgressBar(engine: engine, status: status, showsEnds: false)
                if let line = Self.nextPeriod(status, engine: engine) {
                    Text(line)
                        .font(.custom("DMSans-Regular", size: 14, relativeTo: .subheadline))
                        .foregroundStyle(Color.cardInk)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background(.white.opacity(0.4), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.8), lineWidth: 0.8))
            .shadow(color: Color(hex: 0xB0587F).opacity(0.15), radius: 12, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens your cycle")
    }

    /// "Next period: Dec 14 to 16 (estimated)".
    static func nextPeriod(_ status: CycleStatus, engine: CycleEngine, on date: Date = .now) -> String? {
        CycleStatusCopy.window(status, engine: engine, on: date).map { "Next period: \($0) (estimated)" }
    }
}

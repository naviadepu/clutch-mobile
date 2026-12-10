import SwiftUI

/// Above today's cards when it matters: "Did your period start?" when
/// it's due, "Still on your period?" once it's run its usual length. One
/// tap answers; "Not yet" or "Yes" hides it until tomorrow.
struct PeriodQuestion: View {
    @ObservedObject var model: GardenModel
    var onAnswer: (String) -> Void = { _ in }

    @AppStorage("periodQuestion.dismissed") private var dismissedDay = ""

    private enum Kind { case didItStart, stillGoing }

    private var todayKey: String { DayLogStore.dayKey(for: model.log.date) }

    private var kind: Kind? {
        guard dismissedDay != todayKey, !model.isFinished else { return nil }
        let engine = model.engine
        let today = model.log.date
        if let day = engine.periodDay(for: today) {
            return day >= engine.usualPeriodLength && !model.log.periodEnded ? .stillGoing : nil
        }
        return model.offersPeriodStart && !model.log.periodStarted ? .didItStart : nil
    }

    var body: some View {
        if let kind {
            VStack(spacing: 10) {
                Text(kind == .didItStart ? "Did your period start?" : "Still on your period?")
                    .font(.system(size: 16, design: .serif).italic())
                    .foregroundStyle(Color.ink)
                HStack(spacing: 8) {
                    switch kind {
                    case .didItStart:
                        pill("Today", filled: true) {
                            PeriodEditor.start(on: model.log.date)
                            answered("Period logged. Flow comes last today.")
                        }
                        Menu {
                            ForEach(1...4, id: \.self) { back in
                                let day = date(back)
                                Button(back == 1 ? "Yesterday" : day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())) {
                                    PeriodEditor.start(on: day)
                                    answered("Period logged from \(PeriodEditor.label(day)).")
                                }
                            }
                        } label: { pillLabel("Earlier", symbol: "chevron.down", filled: false) }
                        pill("Not yet", filled: false) { answered("Okay, I'll ask again tomorrow.", logged: false) }

                    case .stillGoing:
                        pill("Yes", filled: true) { answered("Got it. Flow's on the last card.", logged: false) }
                        Menu {
                            Button("My last day was yesterday") { end(lastDayBack: 1) }
                            Button("My last day was 2 days ago") { end(lastDayBack: 2) }
                            Button("My last day was 3 days ago") { end(lastDayBack: 3) }
                        } label: { pillLabel("It ended", symbol: "chevron.down", filled: false) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background(.white.opacity(0.35), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.8), lineWidth: 0.8))
            .shadow(color: Color(hex: 0xB0587F).opacity(0.15), radius: 10, y: 4)
        }
    }

    private func date(_ daysBack: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -daysBack, to: model.log.date) ?? model.log.date
    }

    private func end(lastDayBack: Int) {
        guard let start = model.engine.cycleStart(for: model.log.date) else { return }
        // The first day without bleeding, never before the period began.
        let firstWithout = max(date(lastDayBack - 1), Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start)
        PeriodEditor.end(firstDayWithout: firstWithout)
        answered("Period ended. Logged.")
    }

    private func answered(_ line: String, logged: Bool = true) {
        withAnimation(.easeInOut(duration: 0.25)) { dismissedDay = todayKey }
        onAnswer(line)
    }

    private func pill(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { pillLabel(title, symbol: nil, filled: filled) }
            .buttonStyle(.plain)
    }

    private func pillLabel(_ title: String, symbol: String?, filled: Bool) -> some View {
        HStack(spacing: 4) {
            if filled { Image(systemName: "drop.fill").font(.system(size: 11)) }
            Text(title)
            if let symbol { Image(systemName: symbol).font(.system(size: 9, weight: .semibold)) }
        }
        .font(.custom("HelveticaNeue-Medium", size: 14))
        .foregroundStyle(filled ? Color.white : Color.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(filled ? Color(hex: 0xD98AA5) : Color.white.opacity(0.6), in: Capsule())
    }
}

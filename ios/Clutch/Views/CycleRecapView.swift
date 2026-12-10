import SwiftUI

/// Right after today's check-in (and the bouquet share card): what she
/// logged today, where she is in her cycle, and her week so far.
struct CycleRecapView: View {
    var onSeeEverything: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @State private var data = DetailsData.load()

    private var week: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: data.date)
        return (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    /// Check-ins since this cycle started (or this week, before there's a cycle).
    private var checkInsThisCycle: Int {
        let since = data.engine.cycleStart(for: data.date) ?? week.first ?? data.date
        return data.engine.logs.filter { $0.date >= since && $0.date <= data.date }.count
    }

    var body: some View {
        ClutchPage(title: "your cycle", subtitle: data.dayLabel) {
            Panel(padding: 18) {
                Text("TODAY YOU LOGGED").detailsLabel()
                if logged.isEmpty {
                    Text("A quiet day. Checking in still counts.").detailsBody()
                } else {
                    ChipFlow {
                        ForEach(logged) { item in
                            HStack(spacing: 6) {
                                item.icon
                                Text(item.title)
                            }
                            .font(.custom("DMSans-Regular", size: 13))
                            .foregroundStyle(Color.cardInk)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.strawberry.opacity(0.7), in: Capsule())
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }

            Panel(padding: 18) {
                Text("WHERE YOU ARE").detailsLabel()
                TodayCycleSection(data: data, startsExpanded: true)
            }

            Panel(padding: 18) {
                HStack {
                    Text("THIS WEEK").detailsLabel()
                    Spacer()
                    Label("\(checkInsThisCycle) this cycle", systemImage: "checkmark.circle.fill")
                        .font(.custom("DMSans-Regular", size: 12))
                        .foregroundStyle(Color.matcha)
                }
                HStack(spacing: 0) {
                    ForEach(week, id: \.self) { day in
                        let log = data.engine.log(on: day)
                        let isToday = Calendar.current.isDate(day, inSameDayAs: data.date)
                        VStack(spacing: 5) {
                            ZStack {
                                if let mood = log?.mood {
                                    MoodFace(level: mood, size: 28)
                                } else if log != nil {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Color.matcha)
                                        .frame(width: 28, height: 28)
                                        .background(Color.matcha.opacity(0.15), in: Circle())
                                } else {
                                    Circle().strokeBorder(Color.cardRule, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                                        .frame(width: 28, height: 28)
                                }
                            }
                            if data.engine.isOnPeriod(day) || log?.flow?.isBleeding == true {
                                Image(systemName: "drop.fill").font(.system(size: 8)).foregroundStyle(CycleEngine.Phase.period.tint)
                            } else {
                                Color.clear.frame(height: 8)
                            }
                            Text(day.formatted(.dateTime.weekday(.narrow)))
                                .font(.custom(isToday ? "DMSans-Regular" : "DMSans-Light", size: 11))
                                .foregroundStyle(isToday ? Color.cardInk : Color.cardSoft)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide)) + (log == nil ? ": no check-in" : log?.mood.map { ": mood \($0) of 5" } ?? ": checked in"))
                    }
                }
            }

            HStack(spacing: 10) {
                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onSeeEverything() }
                } label: {
                    Label("Full details", systemImage: "chart.bar")
                        .font(.custom("DMSans-Regular", size: 15))
                        .foregroundStyle(Color.cardInk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.cream, in: Capsule())
                }
                Button { dismiss() } label: {
                    Text("Done")
                        .font(.custom("DMSans-Regular", size: 15))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.cardInk, in: Capsule())
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: What she logged

    private struct Logged: Identifiable {
        let id: String
        let title: String
        let icon: AnyView
    }

    private var logged: [Logged] {
        let today = data.today
        var items: [Logged] = []
        let sf: (String) -> AnyView = { AnyView(Image(systemName: $0).font(.system(size: 12))) }
        if today.periodStarted { items.append(Logged(id: "started", title: "Period started", icon: sf("drop.fill"))) }
        if let flow = today.flow, flow.isBleeding { items.append(Logged(id: "flow", title: "\(flow.title) flow", icon: sf("drop"))) }
        if today.periodEnded { items.append(Logged(id: "ended", title: "Period ended", icon: sf("drop.halffull"))) }
        if let mood = today.mood {
            items.append(Logged(id: "mood", title: LevelScale.moodTitles[mood - 1], icon: AnyView(MoodFace(level: mood, size: 16))))
        }
        if let energy = today.energy {
            items.append(Logged(id: "energy", title: "\(LevelScale.energyTitles[energy - 1]) energy", icon: sf(LogIcon.energy(energy))))
        }
        for symptom in Symptom.catalog where today.said(symptom.id) {
            items.append(Logged(id: symptom.id, title: symptom.label, icon: sf(LogIcon.symptom(symptom.id))))
        }
        return items
    }
}

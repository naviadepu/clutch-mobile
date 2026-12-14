import SwiftUI

/// Everything the tracker screen reads and the edits it can make. Built
/// from the stored logs every time, like the rest of the engine.
@MainActor
final class TrackerModel: ObservableObject {
    @Published private(set) var engine: CycleEngine
    @Published private(set) var profile: CycleProfile
    let today: Date

    init(now: Date = .now) {
        today = Calendar.current.startOfDay(for: now)
        let profile = CycleProfile.load() ?? CycleProfile()
        self.profile = profile
        engine = CycleEngine(logs: DayLogStore.allLogs(), profile: profile)
    }

    func reload() {
        profile = CycleProfile.load() ?? CycleProfile()
        engine = CycleEngine(logs: DayLogStore.allLogs(), profile: profile)
    }

    /// After an edit here: reload, and let the home screen know.
    func changed() {
        reload()
        NotificationCenter.default.post(name: .clutchHistoryChanged, object: nil)
    }

    var window: CycleEngine.PeriodWindow? { engine.nextPeriodWindow(after: today) }
    var periodDay: Int? { engine.periodDay(for: today) }
    var cycleDay: Int? { engine.cycleDay(for: today) }
    var status: CycleStatus { engine.status(on: today) }
    var hardPositions: Set<Int> { engine.usualHardPositions }

    // MARK: Edits

    /// "My period started" on any day, today included.
    func startPeriod(on date: Date) {
        PeriodEditor.start(on: date)
        reload()
    }

    /// No bleeding from this day on.
    func endPeriod(on date: Date) {
        PeriodEditor.end(firstDayWithout: date)
        reload()
    }

    /// Press and hold a day: how heavy it was. A day that wasn't part of a
    /// period joins one first.
    func setFlow(_ flow: Flow, on date: Date) {
        let day = Calendar.current.startOfDay(for: date)
        guard day <= today else { return }
        let wasPeriod = mark(for: day).isPeriod
        let before = PeriodEditor.capture(around: day)
        if !wasPeriod { applyToggle(day) }
        PeriodEditor.setFlow(flow, on: day)
        changed()
        UndoCenter.shared.show("\(flow.title) flow on \(PeriodEditor.label(day))") { [weak self] in
            PeriodEditor.restore(before)
            self?.changed()
        }
    }

    /// One tap on a past day (or today) on the calendar: adds it to her
    /// period, or takes it off. Returns a short line saying what changed.
    @discardableResult
    func togglePeriodDay(_ date: Date) -> String? {
        let day = Calendar.current.startOfDay(for: date)
        guard day <= today else { return nil }
        let before = PeriodEditor.capture(around: day)
        guard let message = applyToggle(day) else { return nil }
        UndoCenter.shared.show(message) { [weak self] in
            PeriodEditor.restore(before)
            self?.changed()
        }
        return message
    }

    /// Flow from the log page, where every choice (and taking it back) is
    /// allowed on any past day. No undo bar: the page has its own.
    func logFlow(_ flow: Flow?, on date: Date) {
        let day = Calendar.current.startOfDay(for: date)
        guard day <= today else { return }
        let wasPeriod = mark(for: day).isPeriod

        if flow?.isBleeding == true {
            // Next to a period, the day joins it. On its own, the engine
            // decides whether it's a new start.
            if !wasPeriod, isStart(engine.day(1, from: day)) || mark(for: engine.day(-1, from: day)).isPeriod { applyToggle(day) }
        } else if wasPeriod, isStart(day) || flow == .noFlow {
            // A first day moves the start on; "none" later ends the period.
            if mark(for: day) == .assumed && !isStart(day) { PeriodEditor.markEnd(day) } else if mark(for: day) == .period { applyToggle(day) }
        }

        var log = DayLogStore.loadOrCreate(for: day)
        log.flow = flow
        if flow != .noFlow { log.periodEnded = false }
        log.track(.flow)
        DayLogStore.save(log)
        changed()
    }

    @discardableResult
    private func applyToggle(_ date: Date) -> String? {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        guard day <= today else { return nil }
        let label = day.formatted(.dateTime.month(.abbreviated).day())
        let next = engine.day(1, from: day)
        let previous = engine.day(-1, from: day)

        if mark(for: day) == .assumed {
            // Filled in from her usual length: a tap confirms it.
            PeriodEditor.setFlow(.medium, on: day)
            changed()
            return "Logged \(label) as a period day"
        }

        if mark(for: day) == .period {
            if isStart(day) {
                // Taking off the first day: the period now starts the next day, if that one counts.
                let nextCounts = next <= today && mark(for: next).isPeriod
                PeriodEditor.clearStart(day, otherStarts: engine.periodStarts)
                if nextCounts { PeriodEditor.markStart(next) }
                changed()
            } else {
                // Taking off a later day ends the period just before it.
                PeriodEditor.markEnd(day)
                changed()
            }
            return "Took \(label) off your period"
        }

        if mark(for: previous).isPeriod {
            // The day after a period: stretch the period one more day.
            var log = DayLogStore.loadOrCreate(for: day)
            log.periodEnded = false
            if log.flow?.isBleeding != true { log.flow = .medium }
            DayLogStore.save(log)
            if next <= today, DayLogStore.load(for: next)?.flow?.isBleeding != true {
                var after = DayLogStore.loadOrCreate(for: next)
                after.periodEnded = true
                after.flow = .noFlow
                DayLogStore.save(after)
            }
            changed()
        } else {
            // The day before a start moves the start back; otherwise it's a new start.
            if isStart(next), var log = DayLogStore.load(for: next) {
                log.periodStarted = false
                DayLogStore.save(log)
            }
            PeriodEditor.markStart(day)
            changed()
        }
        return "Added \(label) to your period"
    }

    func isStart(_ date: Date) -> Bool {
        engine.periodStarts.contains { Calendar.current.isDate($0, inSameDayAs: date) }
    }

    // MARK: Calendar

    /// `period` is bleeding she logged; `assumed` is a past day (or today)
    /// inside her usual period length that she hasn't logged.
    enum DayMark {
        case period, assumed, predicted, window, none
        var isPeriod: Bool { self == .period || self == .assumed }
    }

    func mark(for date: Date) -> DayMark {
        let day = Calendar.current.startOfDay(for: date)
        if day <= today {
            if engine.isPeriodLogged(on: day) { return .period }
            if engine.isOnPeriod(day) { return .assumed }
            return .none
        }
        // The rest of a period that's running now.
        if periodDay != nil, let start = engine.cycleStart(for: today),
           day <= engine.day(engine.usualPeriodLength - 1, from: start) {
            return .predicted
        }
        guard let window, !window.isLate else { return .none }
        let likelyEnd = engine.day(engine.usualPeriodLength - 1, from: window.likely)
        if day >= window.likely && day <= likelyEnd { return .predicted }
        if day >= window.earliest && day <= window.latest { return .window }
        return .none
    }

    func isUsuallyHard(_ date: Date) -> Bool {
        guard let position = engine.position(for: date) else { return false }
        return hardPositions.contains(position)
    }
}

/// The tracker: one wheel that shows the whole cycle at a glance, three
/// buttons, and the month. Everything else is a tap away.
struct TrackerView: View {
    @StateObject private var model = TrackerModel()
    @State private var month = Calendar.current.startOfDay(for: .now)
    @State private var pickingStart = false
    @State private var pickedStart = Date.now
    @State private var headsUp = GentleNudges.hardDayOn
    @State private var note: String?
    /// What the last tap on the calendar changed.
    @State private var dayNote: String?
    /// The day open on the log page.
    @State private var logging: LoggedDay?
    @State private var importing = false
    @State private var showingBasis = false
    @State private var explainingLate = false
    /// Set when the late page asks for the date picker, which opens after it closes.
    @State private var addingPeriod = false
    /// The phase she tapped, on the ring or its tile; nil shows today's.
    @State private var picked: CycleEngine.Phase?

    var body: some View {
        ClutchPage(title: "your cycle", glows: true) {
            CycleWheel(model: model, diameter: 284, selection: $picked)
                .frame(maxWidth: .infinity)

            if model.cycleDay != nil { estimates }
            PhasePicker(engine: model.engine, today: model.status.phase, picked: $picked)

            logButton
            SuggestionsPanel(engine: model.engine, date: model.today) { logging = LoggedDay(date: model.today) }
            InsightsPanel(engine: model.engine, date: model.today)
            actions

            GlassPanel {
                Text("Anything else today?").font(CycleType.strong(17)).foregroundStyle(Color.cardInk)
                SymptomPicker()
            }
            if let note { Text(note).detailsSmall().frame(maxWidth: .infinity) }

            // New to Clutch but not to tracking: bring the history in.
            if model.engine.plausibleCycles.count < 2 && !PeriodImport.hasImported(.clue) && !HealthSync.shared.isConnected {
                Button { importing = true } label: {
                    HStack(spacing: 12) {
                        AuraTile(palette: AuraTile.hints[2], symbol: "square.and.arrow.down").frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Used Clue or another app?").font(CycleType.text(15)).foregroundStyle(Color.cardInk)
                            Text("Bring your history for sharper predictions").font(CycleType.text(12)).foregroundStyle(Color.cardSoft)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium)).foregroundStyle(Color.cardSoft)
                    }
                    .padding(14)
                    .glass(RoundedRectangle(cornerRadius: 26, style: .continuous), milk: 0.46)
                }
                .buttonStyle(.plain)
            }

            calendar
        }
        .overlay(alignment: .bottom) { UndoToast().padding(.bottom, 24) }
        .onReceive(NotificationCenter.default.publisher(for: .clutchHistoryChanged)) { _ in model.reload() }
        .sheet(item: $logging) { LogDayView(date: $0.date) }
        .sheet(isPresented: $importing, onDismiss: model.reload) { ImportView() }
        .sheet(isPresented: $explainingLate, onDismiss: {
            guard addingPeriod else { return }
            addingPeriod = false
            pickedStart = .now
            pickingStart = true
        }) { LateSheet(engine: model.engine, date: model.today) { addingPeriod = true } }
        .sheet(isPresented: $pickingStart) {
            NavigationStack {
                DatePicker("Started on", selection: $pickedStart, in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(Color.matcha)
                    .padding()
                    .navigationTitle("When did it start?")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { pickingStart = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") { model.startPeriod(on: pickedStart); pickingStart = false }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
        }
    }

    /// When the next period's expected, with what that rests on a tap away,
    /// and the one answer that changes whether phases can be estimated.
    private var estimates: some View {
        VStack(spacing: 2) {
            if let text = CycleStatusCopy.explanation(model.status, engine: model.engine) { Text(text) }
            if case .late = model.status.kind {
                Button { explainingLate = true } label: {
                    HStack(spacing: 5) {
                        Text("Why might it be late?").font(CycleType.strong(14))
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(Color.rose)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .glass(Capsule(), milk: 0.6, lifted: false)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 6)
            }
            if let line = HomeStatusCard.nextPeriod(model.status, engine: model.engine, on: model.today) {
                Button { showingBasis.toggle() } label: {
                    HStack(spacing: 6) {
                        Text(line).font(CycleType.text(15))
                        Image(systemName: "info.circle").font(.system(size: 14))
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("How this is estimated")
                if showingBasis {
                    if let basis = CycleStatusCopy.basis(model.engine) { Text(basis) }
                    EstimateNote()
                }
            }
            if model.profile.birthControl == nil {
                BirthControlMenu(current: nil) {
                    Text("On birth control?")
                        .font(CycleType.text(13))
                        .underline()
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                }
            }
        }
        .font(CycleType.text(13))
        .foregroundStyle(Color.cardInk)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    // MARK: Log

    private struct LoggedDay: Identifiable {
        let date: Date
        var id: Date { date }
    }

    private var logButton: some View {
        let count = model.engine.log(on: model.today)?.answeredSections.count ?? 0
        return Button { logging = LoggedDay(date: model.today) } label: {
            HStack(spacing: 8) {
                Image(systemName: count == 0 ? "plus" : "checkmark").font(.system(size: 14, weight: .semibold))
                Text(count == 0 ? "Log today" : "Today \u{00B7} \(count) logged").font(CycleType.strong(17))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .roseGlow(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens today's log")
    }

    // MARK: Actions

    private var actions: some View {
        HStack(spacing: 8) {
            if model.periodDay == nil {
                Button { model.startPeriod(on: .now) } label: {
                    IconBubble(symbol: "drop.fill", title: "Started today", filled: true, font: CycleType.text(13))
                }
            } else {
                Button { model.endPeriod(on: .now) } label: {
                    IconBubble(symbol: "drop", title: "Ended today", filled: true, font: CycleType.text(13))
                }
            }
            Button { pickedStart = .now; pickingStart = true } label: {
                IconBubble(symbol: "calendar.badge.plus", title: "Another day", font: CycleType.text(13))
            }
            Button { importing = true } label: {
                IconBubble(symbol: "square.and.arrow.down", title: "Import", font: CycleType.text(13))
            }
            .accessibilityHint("Bring in your history from Clue or Apple Health")
            Button { headsUp.toggle(); setHeadsUp(headsUp) } label: {
                IconBubble(symbol: headsUp ? "bell.fill" : "bell", title: headsUp ? "Heads-up on" : "Heads-up", filled: headsUp, font: CycleType.text(13))
            }
            .accessibilityHint("A note the evening before your usually harder days")
        }
        .buttonStyle(.plain)
    }

    private func setHeadsUp(_ on: Bool) {
        Task {
            if on {
                let ok = await LocalReminders.requestPermission()
                GentleNudges.hardDayOn = ok
                headsUp = ok
                note = ok
                    ? (model.hardPositions.isEmpty ? "I'll warn you once I've spotted your harder days." : "I'll warn you the evening before a harder day.")
                    : "Turn on notifications for Clutch in Settings first."
                WidgetBridge.refresh()
            } else {
                GentleNudges.hardDayOn = false
                LocalReminders.cancel(id: GentleNudges.hardDayID)
                note = nil
            }
        }
    }

    // MARK: Calendar

    private var calendar: some View {
        GlassPanel {
            HStack {
                Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left").frame(width: 32, height: 32) }
                    .accessibilityLabel("Previous month")
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .font(CycleType.strong(18))
                    .tracking(-0.4)
                Spacer()
                Button { shiftMonth(1) } label: { Image(systemName: "chevron.right").frame(width: 32, height: 32) }
                    .accessibilityLabel("Next month")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.cardInk)
            .buttonStyle(.plain)

            Text(dayNote ?? "Tap a day to see or change it. Press and hold for flow.")
                .font(dayNote == nil ? CycleType.text(13) : CycleType.strong(13))
                .foregroundStyle(dayNote == nil ? Color.cardSoft : Color.cardInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .contentTransition(.opacity)

            let days = monthDays
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(Array(Calendar.current.veryShortStandaloneWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol).font(CycleType.text(12)).foregroundStyle(Color.cardSoft)
                }
                ForEach(days.indices, id: \.self) { i in
                    if let day = days[i] { dayCell(day) } else { Color.clear.frame(height: 34) }
                }
            }

            HStack(spacing: 14) {
                legendItem(Circle().fill(CycleEngine.Phase.period.flow), "period")
                legendItem(Circle().strokeBorder(Color(hex: 0xD42E6C), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])), "estimated")
                legendItem(Circle().fill(Color.cardInk.opacity(0.55)).frame(width: 5, height: 5), "logged")
                legendItem(Circle().fill(Color.matcha.opacity(0.6)).frame(width: 5, height: 5), "often harder")
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func legendItem(_ shape: some View, _ label: String) -> some View {
        HStack(spacing: 4) {
            shape.frame(width: 10, height: 10)
            Text(label).font(CycleType.text(12)).foregroundStyle(Color.cardInk)
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let mark = model.mark(for: day)
        let isToday = Calendar.current.isDate(day, inSameDayAs: model.today)
        let pink = CycleEngine.Phase.period.flow
        let hasMore = model.engine.log(on: day)?.answeredSections.contains { $0 != .flow } == true
        return Button {
            if day > model.today {
                dayNote = "That's a guess for later. Tap a past day to log it."
            } else {
                dayNote = nil
                logging = LoggedDay(date: day)
            }
        } label: {
            VStack(spacing: 2) {
                Text("\(Calendar.current.component(.day, from: day))")
                    .font(isToday ? CycleType.strong(15) : CycleType.text(15))
                    .foregroundStyle(Color.cardInk)
                    .frame(width: 32, height: 32)
                    .background {
                        switch mark {
                        case .period: Circle().fill(pink)
                        case .assumed, .predicted: Circle().fill(pink.opacity(0.2)).overlay(Circle().strokeBorder(Color(hex: 0xD42E6C), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])))
                        case .window: Circle().strokeBorder(Color(hex: 0xD42E6C).opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        case .none: EmptyView()
                        }
                    }
                    .overlay { if isToday { Circle().strokeBorder(Color.cardInk, lineWidth: 1.2) } }
                HStack(spacing: 2) {
                    if hasMore { Circle().fill(Color.cardInk.opacity(0.55)).frame(width: 4, height: 4) }
                    if model.isUsuallyHard(day) { Circle().fill(Color.matcha.opacity(0.6)).frame(width: 4, height: 4) }
                }
                .frame(height: 4)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            if day <= model.today {
                Section("Flow on \(day.formatted(.dateTime.month(.abbreviated).day()))") {
                    ForEach([Flow.light, .medium, .heavy]) { flow in
                        Button { model.setFlow(flow, on: day) } label: {
                            Label(flow.title, systemImage: model.engine.log(on: day)?.flow == flow ? "checkmark" : "drop")
                        }
                    }
                }
            }
        }
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted) + spoken(mark) + (hasMore ? ", has a log" : ""))
        .accessibilityHint(day > model.today ? "A day that hasn't happened yet"
            : "Opens this day's log")
    }

    private func spoken(_ mark: TrackerModel.DayMark) -> String {
        switch mark {
        case .period: ", period, logged"
        case .assumed: ", period, estimated, not logged"
        case .predicted: ", period estimated"
        case .window: ", period possible"
        case .none: ""
        }
    }

    private var monthDays: [Date?] {
        let calendar = Calendar.current
        guard let start = calendar.date(from: calendar.dateComponents([.year, .month], from: month)),
              let range = calendar.range(of: .day, in: .month, for: start) else { return [] }
        let lead = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: lead) + range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: start) }
    }

    private func shiftMonth(_ by: Int) {
        month = Calendar.current.date(byAdding: .month, value: by, to: month) ?? month
    }
}

/// The whole cycle as a ring of color: each phase melts into the next with
/// its name on it, one phase is lifted out and named in the middle, and a
/// dot rides the rim at today. The lifted phase is today's, or whichever
/// one she tapped.
///
/// When her phase days can't be estimated the four pieces are drawn equal,
/// as a picture of the order, with no dot. Hormonal birth control gets a
/// plain ring, since the phases don't apply.
struct CycleWheel: View {
    @ObservedObject var model: TrackerModel
    var diameter: CGFloat = 270
    /// Set where the ring can be explored: tapping a piece picks it,
    /// tapping the middle goes back to today.
    var selection: Binding<CycleEngine.Phase?>?
    /// On home, where the whole ring opens her cycle: an arrow by the name
    /// and a small hop from the cloud say it can be tapped.
    var opensCycle = false

    /// A slim band, with the names just outside it.
    private var line: CGFloat { diameter * 0.07 }
    private var nameRadius: CGFloat { diameter / 2 + line / 2 + diameter * 0.052 }

    private struct Slice: Identifiable {
        let phase: CycleEngine.Phase
        let start: Double
        let end: Double
        var id: CycleEngine.Phase { phase }
    }

    var body: some View {
        let status = model.status
        let length = Double(max(model.engine.phaseSpans.last?.lastDay ?? 28, 1))
        let radius = diameter / 2
        let pieces = slices(length)
        let plain = model.engine.usesHormonalBirthControl
        // Another phase than today's, if she's looking at one.
        let picked = plain || selection?.wrappedValue == status.phase ? nil : selection?.wrappedValue
        let shown = picked ?? status.phase

        ZStack {
            ring(pieces, lifted: shown)
            if !plain {
                ForEach(pieces) { slice in
                    ArcText(text: slice.phase.shortName, fraction: (slice.start + slice.end) / 2, radius: nameRadius,
                            room: slice.end - slice.start, size: diameter * 0.047, bold: slice.phase == shown)
                        .frame(width: nameRadius * 2 + 24, height: nameRadius * 2 + 24)
                }
            }
            if showsProgress, let day = status.cycleDay {
                Circle()
                    .fill(.white)
                    .overlay(Circle().fill(Color.rose).padding(line * 0.3))
                    .frame(width: line * 1.05, height: line * 1.05)
                    .shadow(color: Color.cardInk.opacity(0.25), radius: 3, y: 1)
                    .offset(point(at: min(Double(day) - 0.5, length - 0.5) / length, radius: radius))
            }
            VStack(spacing: 0) {
                FuzzyCloud(face: picked?.cloud ?? face(status))
                    .frame(width: diameter * 0.29)
                    .modifier(CloudHop(isOn: opensCycle))
                    .padding(.bottom, diameter * 0.015)
                Text(picked?.shortName ?? name(status))
                    .font(.custom("HelveticaNeue-Light", size: diameter * 0.125))
                    .tracking(-diameter * 0.004)
                    .lineLimit(1)
                    .overlay(alignment: .trailing) {
                        // Beside the name, which stays centered.
                        if opensCycle {
                            Image(systemName: "chevron.right")
                                .font(.system(size: diameter * 0.055, weight: .medium))
                                .foregroundStyle(Color.rose)
                                .offset(x: diameter * 0.075, y: diameter * 0.008)
                        }
                    }
                if let line = picked.map(days) ?? today(status) {
                    Text(line)
                        .font(.custom("HelveticaNeue", size: diameter * 0.05))
                        .foregroundStyle(Color.cardInk.opacity(0.75))
                        .padding(.top, diameter * 0.012)
                }
            }
            .foregroundStyle(Color.cardInk)
            // Inside the ring, so big text sizes shrink to fit instead.
            .minimumScaleFactor(0.6)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .frame(width: diameter * 0.78)
            .id(shown)
            .transition(.opacity)
        }
        .frame(width: diameter, height: diameter)
        .padding(diameter * 0.115)
        .modifier(RingTaps(isOn: selection != nil && !plain) { location, size in
            let dx = location.x - size.width / 2, dy = location.y - size.height / 2
            let distance = hypot(dx, dy)
            // Wider than it looks, so the slim band is still easy to hit.
            guard distance < nameRadius + 14 else { return }
            guard distance > radius - 28 else { return pick(nil) }
            let turn = atan2(dx, -dy) / (2 * .pi)
            let fraction = turn < 0 ? turn + 1 : turn
            pick(pieces.first { fraction >= $0.start && fraction < $0.end }?.phase)
        })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(picked.map { "\($0.shortName), \(days($0))" }
            ?? [name(status), status.cycleDay.map { "day \($0)" }, tag(status)].compactMap { $0 }.joined(separator: ", "))
    }

    private func pick(_ phase: CycleEngine.Phase?) {
        guard let selection, selection.wrappedValue != phase else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { selection.wrappedValue = phase }
    }

    private func ring(_ slices: [Slice], lifted: CycleEngine.Phase?) -> FlowRing {
        // The phases don't apply on hormonal birth control: one soft pink.
        if model.engine.usesHormonalBirthControl {
            let pink = CycleEngine.Phase.period.flow
            return FlowRing(colors: [.init(start: 0, end: 0.5, color: pink, deep: pink), .init(start: 0.5, end: 1, color: Color(hex: 0xFFCFDD), deep: pink)],
                            diameter: diameter, line: line)
        }
        let arcs = slices.map { FlowRing.Arc(start: $0.start, end: $0.end, color: $0.phase.flow, deep: $0.phase.flowDeep) }
        return FlowRing(colors: arcs, lifted: slices.firstIndex { $0.phase == lifted }.map { arcs[$0] }, diameter: diameter, line: line)
    }

    /// "Day 4 · estimated" under today's phase.
    private func today(_ status: CycleStatus) -> String? {
        let day = status.cycleDay.map { "Day \($0)" }
        let parts = [day == name(status) ? nil : day, tag(status)?.lowercased()].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    /// When a phase she tapped usually falls for her, if that's known.
    private func days(_ phase: CycleEngine.Phase) -> String {
        guard showsProgress, model.engine.phaseBlocker == nil,
              let span = model.engine.phaseSpans.first(where: { $0.phase == phase }) else { return phase.gist }
        return span.firstDay == span.lastDay ? "Around day \(span.firstDay)" : "Around days \(span.firstDay)\u{2013}\(span.lastDay)"
    }

    private var showsProgress: Bool {
        model.engine.knowsCycleLength && model.status.window != nil
    }

    private func slices(_ length: Double) -> [Slice] {
        guard showsProgress, model.engine.phaseBlocker == nil else {
            return CycleEngine.Phase.allCases.enumerated().map { Slice(phase: $1, start: Double($0) / 4, end: Double($0 + 1) / 4) }
        }
        return model.engine.phaseSpans.map { Slice(phase: $0.phase, start: Double($0.firstDay - 1) / length, end: Double($0.lastDay) / length) }
    }

    private func point(at fraction: Double, radius: CGFloat) -> CGSize {
        let angle = fraction * 2 * .pi - .pi / 2
        return CGSize(width: cos(angle) * radius, height: sin(angle) * radius)
    }

    private func name(_ status: CycleStatus) -> String {
        if let phase = status.phase { return phase.shortName }
        if case .late = status.kind { return "Maybe late" }
        return status.cycleDay.map { "Day \($0)" } ?? "Your cycle"
    }

    /// The short name drops "Estimated" from ovulation, so the tag says it.
    private func tag(_ status: CycleStatus) -> String? {
        status.phase == .ovulation ? "Estimated" : CycleStatusCopy.badge(status)
    }

    private func face(_ status: CycleStatus) -> FuzzyCloud.Face {
        if let phase = status.phase { return phase.cloud }
        if case .late = status.kind { return .anxious }
        return .happy
    }
}

/// A quick hop every few seconds, then still again.
private struct CloudHop: ViewModifier {
    let isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if isOn && !reduceMotion {
            content.keyframeAnimator(initialValue: CGFloat(0), repeating: true) { cloud, lift in
                cloud.offset(y: -lift)
            } keyframes: { _ in
                KeyframeTrack(\.self) {
                    LinearKeyframe(0, duration: 2.6)
                    CubicKeyframe(9, duration: 0.22)
                    CubicKeyframe(0, duration: 0.2)
                    CubicKeyframe(4, duration: 0.16)
                    SpringKeyframe(0, duration: 0.4)
                }
            }
        } else {
            content
        }
    }
}

/// Taps on the ring, only where there's something to pick.
private struct RingTaps: ViewModifier {
    let isOn: Bool
    let onTap: (CGPoint, CGSize) -> Void

    func body(content: Content) -> some View {
        if isOn {
            content.overlay {
                GeometryReader { geo in
                    Color.clear
                        .contentShape(Circle())
                        .onTapGesture { onTap($0, geo.size) }
                }
            }
        } else {
            content
        }
    }
}

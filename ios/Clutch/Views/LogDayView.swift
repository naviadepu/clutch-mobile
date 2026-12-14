import SwiftUI

/// One day's log being edited. Every tap saves straight away; `undo` takes
/// back the last one.
@MainActor
final class LogDayModel: ObservableObject {
    @Published private(set) var day: Date
    @Published private(set) var log: DayLog
    @Published var note: String
    @Published private(set) var canUndo = false
    /// Days in the strip with anything logged.
    @Published private(set) var loggedDays: Set<Date> = []

    let today: Date
    private let tracker = TrackerModel()
    private var undos: [PeriodEditor.Snapshot] = []
    private var beforeNote: PeriodEditor.Snapshot?
    private let calendar = Calendar.current

    init(date: Date) {
        let calendar = Calendar.current
        let now = calendar.startOfDay(for: .now)
        let day = min(calendar.startOfDay(for: date), now)
        today = now
        self.day = day
        let log = Self.stored(day)
        self.log = log
        note = log.note ?? ""
        findLoggedDays()
    }

    /// The seven days ending with the week this day is in, never past today.
    var week: [Date] {
        let back = calendar.dateComponents([.day], from: day, to: today).day ?? 0
        let end = calendar.date(byAdding: .day, value: -(back / 7) * 7, to: today) ?? today
        return (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: end) }
    }

    var isLatestWeek: Bool { week.last == today }

    func open(_ date: Date) {
        saveNote()
        day = min(calendar.startOfDay(for: date), today)
        // Undo only ever speaks about the day on screen.
        undos = []
        canUndo = false
        reload()
        note = log.note ?? ""
    }

    func moveWeek(_ by: Int) {
        guard let date = calendar.date(byAdding: .day, value: by * 7, to: day) else { return }
        open(date)
    }

    func reload() {
        log = Self.stored(day)
        findLoggedDays()
    }

    /// One answer, or taking one back.
    func change(_ edit: (inout DayLog) -> Void) {
        remember()
        // Read it fresh, so nothing saved elsewhere is overwritten.
        var next = Self.stored(day)
        edit(&next)
        DayLogStore.save(next)
        PeriodEditor.changed()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func pickFlow(_ flow: Flow) {
        remember()
        tracker.reload()
        tracker.logFlow(log.flow == flow ? nil : flow, on: day)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// Her words are kept as she types, so closing the app loses nothing.
    func keepNote() {
        var next = Self.stored(day)
        let before = next.note
        next.write(note: note)
        guard next.note != before else { return }
        DayLogStore.save(next)
        log = next
    }

    /// Done writing: let the other screens know.
    func saveNote() {
        keepNote()
        if let before = beforeNote, (before.logs[day] ?? nil)?.note != log.note { push(before) }
        beforeNote = nil
        note = log.note ?? ""
        PeriodEditor.changed()
    }

    /// Undo puts back the note as it was before she started writing.
    func startNote() { beforeNote = PeriodEditor.capture(around: day) }

    func undo() {
        guard let last = undos.popLast() else { return }
        PeriodEditor.restore(last)
        canUndo = !undos.isEmpty
        PeriodEditor.changed()
        reload()
        note = log.note ?? ""
    }

    private func remember() { push(PeriodEditor.capture(around: day)) }

    private func push(_ snapshot: PeriodEditor.Snapshot) {
        undos.append(snapshot)
        if undos.count > 20 { undos.removeFirst() }
        canUndo = true
    }

    private func findLoggedDays() {
        loggedDays = Set(week.filter { !(DayLogStore.load(for: $0)?.answeredSections.isEmpty ?? true) })
    }

    /// Looking at a day doesn't create a log for it.
    private static func stored(_ day: Date) -> DayLog {
        DayLogStore.load(for: day) ?? DayLog(date: day, seed: Int.random(in: 0...Int.max / 2))
    }
}

/// Everything about one day on one page, one tap each. Today by default;
/// the strip at the top goes to any earlier day.
struct LogDayView: View {
    @StateObject private var model: LogDayModel
    @FocusState private var writing: Bool
    /// Her saved note is shown as text until she taps Edit.
    @State private var editingNote = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    init(date: Date = .now) {
        _model = StateObject(wrappedValue: LogDayModel(date: date))
    }

    private var isToday: Bool { model.day == model.today }

    var body: some View {
        ScrollViewReader { page in
            ClutchPage(title: isToday ? "log today" : "log \(model.day.formatted(.dateTime.month(.abbreviated).day()))", glows: true) {
                week
                ForEach(LogSection.allCases) { section in
                    GlassPanel {
                        HStack {
                            Text(isToday || section != .sleep ? section.title : "Sleep")
                                .font(CycleType.strong(17))
                                .foregroundStyle(Color.cardInk)
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 0)
                            if section == .note { noteButton }
                        }
                        content(section)
                    }
                    .id(section)
                }
            }
            .onChange(of: writing) { _, now in
                guard now else { return }
                // Once the keyboard's up, so all of the note sits above it.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showNote(page) }
            }
            .onChange(of: model.note) { if writing { showNote(page) } }
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { if !writing { bar } }
        .onReceive(NotificationCenter.default.publisher(for: .clutchHistoryChanged)) { _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { model.reload() }
        }
        .onChange(of: writing) { _, now in if now { editingNote = true; model.startNote() } else { finishNote() } }
        .onChange(of: model.day) { editingNote = false }
        .onChange(of: model.note) { _, text in
            if text.count > DetailScale.noteLimit { model.note = String(text.prefix(DetailScale.noteLimit)) }
            if writing { model.keepNote() }
        }
        .onDisappear { model.saveNote() }
    }

    // MARK: Days

    private var week: some View {
        HStack(spacing: 2) {
            arrow("chevron.left", "Earlier week") { model.moveWeek(-1) }
            ForEach(model.week, id: \.self) { day in
                let on = day == model.day
                Button { withAnimation(.easeInOut(duration: 0.2)) { model.open(day) } } label: {
                    VStack(spacing: 5) {
                        Text(day.formatted(.dateTime.weekday(.narrow))).font(CycleType.text(12)).foregroundStyle(Color.cardSoft)
                        Text(day.formatted(.dateTime.day()))
                            .font(on ? CycleType.strong(16) : CycleType.text(16))
                            .foregroundStyle(on ? Color.white : Color.cardInk)
                            .frame(width: 36, height: 36)
                            .background { if on { Circle().fill(Color.rose).shadow(color: Color.rose.opacity(0.4), radius: 7, y: 3) } }
                        Circle().fill(Color.cardInk.opacity(model.loggedDays.contains(day) ? 0.55 : 0)).frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(day.formatted(date: .complete, time: .omitted) + (model.loggedDays.contains(day) ? ", has a log" : ""))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            arrow("chevron.right", "Later week") { model.moveWeek(1) }
                .disabled(model.isLatestWeek)
                .opacity(model.isLatestWeek ? 0.25 : 1)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .glass(RoundedRectangle(cornerRadius: 26, style: .continuous), milk: 0.46)
    }

    private func arrow(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.cardInk)
                .frame(width: 26, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    // MARK: Sections

    @ViewBuilder
    private func content(_ section: LogSection) -> some View {
        let log = model.log
        switch section {
        case .flow:
            row(5) {
                ForEach(Flow.allCases) { flow in
                    choice(flow.title, LogIcon.flow(flow), flow.isBleeding ? .rose : .pearl, on: log.flow == flow) { model.pickFlow(flow) }
                }
            }
        case .mood:
            row(5) {
                ForEach(LevelScale.range, id: \.self) { level in
                    choice(LevelScale.moodTitles[level - 1], "", [.dusk, .violet, .aqua, .amber, .rose][level - 1], on: log.mood == level, cloud: .mood(level)) {
                        model.change { $0.pickMood(level) }
                    }
                }
            }
        case .energy:
            row(5) {
                ForEach(LevelScale.range, id: \.self) { level in
                    choice(LevelScale.energyTitles[level - 1], LogIcon.energy(level), .amber, on: log.energy == level) {
                        model.change { $0.pickEnergy(level) }
                    }
                }
            }
        case .body:
            row(4) { symptoms(section) }
        case .feelings:
            row(5) { symptoms(section) }
        case .pain:
            row(4) {
                ForEach(0..<DetailScale.pain.count, id: \.self) { level in
                    choice(DetailScale.pain[level], LogIcon.pain(level), level == 0 ? .pearl : .rose, on: log.pain == level) {
                        model.change { $0.pickPain(level) }
                    }
                }
            }
        case .sleep:
            row(4) {
                ForEach(1...DetailScale.sleep.count, id: \.self) { quality in
                    choice(DetailScale.sleep[quality - 1], LogIcon.sleep(quality), .dusk, on: log.sleepQuality == quality) {
                        model.change { $0.pickSleep(quality) }
                    }
                }
            }
        case .exercise:
            row(4) {
                ForEach(Exercise.allCases) { kind in
                    choice(kind.title, LogIcon.detail(kind.id), .aqua, on: log.exercise?.contains(kind.id) == true) {
                        model.change { $0.toggleExercise(kind) }
                    }
                }
                choice("Rest day", LogIcon.detail("rest"), .pearl, on: log.exercise == []) { model.change { $0.toggleExercise(nil) } }
            }
        case .appetite:
            row(4) {
                ForEach(1...DetailScale.appetite.count, id: \.self) { level in
                    choice(DetailScale.appetite[level - 1], LogIcon.appetite(level), .amber, on: log.appetite == level) {
                        model.change { $0.pickAppetite(level) }
                    }
                }
                choice("Cravings", LogIcon.symptom("cravings"), .rose, on: log.said("cravings")) { model.change { $0.toggleSymptom("cravings") } }
            }
        case .skin:
            row(5) {
                ForEach(SkinChange.allCases) { change in
                    choice(change.title, LogIcon.detail(change.id), .violet, on: log.skin?.contains(change.id) == true) {
                        model.change { $0.toggleSkin(change) }
                    }
                }
                choice("Clear", LogIcon.detail("clear"), .pearl, on: log.skin == []) { model.change { $0.toggleSkin(nil) } }
            }
        case .note:
            if let saved = model.log.note, !editingNote {
                Button(action: editNote) {
                    Text(saved)
                        .font(CycleType.text(17))
                        .lineSpacing(4)
                        .foregroundStyle(Color.cardInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Your note: \(saved)")
                .accessibilityHint("Tap to edit")
            } else {
                TextField("Anything you want to remember", text: $model.note, axis: .vertical)
                    .font(CycleType.text(17))
                    .foregroundStyle(Color.cardInk)
                    .tint(Color.rose)
                    .lineLimit(3...6)
                    .focused($writing)
                    .padding(14)
                    .background(.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.rose.opacity(writing ? 0.6 : 0.15), lineWidth: 1) }
                    .accessibilityIdentifier("note-field")
                    // After Edit, start typing straight away.
                    .onAppear { if editingNote { writing = true } }
            }
            Label(noteFooter, systemImage: model.log.note != nil && !editingNote ? "checkmark" : "lock")
                .font(CycleType.text(12))
                .foregroundStyle(Color.cardSoft)
        }
    }

    // MARK: Note

    /// Done while she's writing, Edit once it's saved. It's on the card, not
    /// on the keyboard, so it's there with a hardware keyboard too.
    @ViewBuilder
    private var noteButton: some View {
        if editingNote {
            Button("Done", action: finishNote)
                .font(CycleType.strong(14))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .roseGlow(Capsule())
                .buttonStyle(.plain)
                .accessibilityLabel("Save note")
        } else if model.log.note != nil {
            Button(action: editNote) {
                Label("Edit", systemImage: "pencil")
                    .font(CycleType.strong(14))
                    .foregroundStyle(Color.rose)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit note")
        }
    }

    private func showNote(_ page: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) { page.scrollTo(LogSection.note, anchor: .bottom) }
    }

    private var noteFooter: String {
        if model.log.note != nil && !editingNote { return "Saved, only on this phone" }
        let left = DetailScale.noteLimit - model.note.count
        return left <= 80 ? "\(left) letters left" : "Only on this phone"
    }

    private func editNote() {
        editingNote = true
    }

    private func finishNote() {
        guard editingNote else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            editingNote = false
            model.saveNote()
        }
        writing = false
    }

    @ViewBuilder
    private func symptoms(_ section: LogSection) -> some View {
        ForEach(section.symptomIDs, id: \.self) { id in
            let label = Symptom.named(id)?.label ?? id
            choice(label.prefix(1).uppercased() + label.dropFirst(), LogIcon.symptom(id), SymptomPicker.palette(id), on: model.log.said(id)) {
                model.change { $0.toggleSymptom(id) }
            }
        }
        choice("None", LogIcon.symptom("none"), .pearl, on: model.log.saidNone(section)) { model.change { $0.toggleNone(section) } }
            .accessibilityLabel("No \(section == .body ? "body symptoms" : "hard feelings")")
    }

    private func row<Content: View>(_ count: Int, @ViewBuilder _ content: () -> Content) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2, alignment: .top), count: typeSize.isAccessibilitySize ? 2 : count)
        return LazyVGrid(columns: columns, spacing: 14) { content() }
    }

    private func choice(_ title: String, _ symbol: String, _ palette: GlowPalette, on: Bool, cloud: FuzzyCloud.Face? = nil, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                GlowDisc(symbol: symbol, palette: palette, on: on, size: 50, cloud: cloud)
                    .scaleEffect(on ? 1.05 : 1)
                Text(title)
                    .font(on ? CycleType.strong(12) : CycleType.text(12))
                    .foregroundStyle(Color.cardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Saved

    private var bar: some View {
        let count = model.log.answeredSections.count
        return HStack(spacing: 14) {
            Label(count == 0 ? "Nothing logged" : "\(count) saved", systemImage: count == 0 ? "circle.dotted" : "checkmark.circle.fill")
                .font(CycleType.strong(15))
                .foregroundStyle(count == 0 ? Color.cardSoft : Color.cardInk)
                .contentTransition(.numericText())
            Spacer(minLength: 0)
            if model.canUndo {
                Button("Undo") { withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { model.undo() } }
                    .font(CycleType.strong(15))
                    .foregroundStyle(Color.rose)
                    .padding(.vertical, 10)
            }
            Button { dismiss() } label: {
                Text("Done")
                    .font(CycleType.strong(15))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .roseGlow(Capsule())
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, 20)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .glass(Capsule(), milk: 0.75)
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
    }
}

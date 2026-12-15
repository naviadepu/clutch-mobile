import SwiftUI
import WidgetKit

/// Home's cloud in its ring, on the Home Screen and Lock Screen.
struct CycleCloudEntry: TimelineEntry {
    let date: Date
    let day: RingDay
    var logged = false
}

struct CycleCloudProvider: TimelineProvider {
    func placeholder(in context: Context) -> CycleCloudEntry { CycleCloudEntry(date: .now, day: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (CycleCloudEntry) -> Void) {
        let entry = entry(at: .now, CycleSnapshot.load())
        // The picker shows what it looks like with a cycle in it.
        completion(context.isPreview && entry.day.cycleDay == nil ? CycleCloudEntry(date: .now, day: .sample) : entry)
    }

    /// Now, then each midnight for a week.
    func getTimeline(in context: Context, completion: @escaping (Timeline<CycleCloudEntry>) -> Void) {
        let snapshot = CycleSnapshot.load(), now = Date.now
        let today = Calendar.current.startOfDay(for: now)
        let midnights = (1...7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
        completion(Timeline(entries: ([now] + midnights).map { entry(at: $0, snapshot) }, policy: .atEnd))
    }

    private func entry(at date: Date, _ snapshot: CycleSnapshot) -> CycleCloudEntry {
        CycleCloudEntry(date: date, day: snapshot.ringDay(on: date), logged: snapshot.logged(on: date))
    }
}

struct CycleCloudWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CycleCloudEntry

    var body: some View {
        Group {
            if family == .accessoryCircular {
                lockScreen.containerBackground(for: .widget) { Color.clear }
            } else {
                CycleCloudCard(day: entry.day, logged: entry.logged, wide: family == .systemMedium)
                    .containerBackground(for: .widget) { GlowBackdrop() }
            }
        }
        .widgetURL(URL(string: "clutch://tracker"))
        // Made for light; it stays that way in Dark Mode.
        .environment(\.colorScheme, .light)
    }

    /// Only a cloud and a number: nothing to read over a shoulder.
    private var lockScreen: some View {
        Gauge(value: entry.day.bead ?? 0) {
            Image(systemName: "cloud.fill")
        } currentValueLabel: {
            if let day = entry.day.cycleDay { Text("\(day)") } else { Image(systemName: "cloud.fill") }
        }
        .gaugeStyle(.accessoryCircular)
        .accessibilityLabel(entry.day.cycleDay.map { "Cycle day \($0)" } ?? "Clutch")
    }
}

struct CycleCloudWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ClutchShared.ringKind, provider: CycleCloudProvider()) { entry in
            CycleCloudWidgetView(entry: entry)
        }
        .configurationDisplayName("Your cycle cloud")
        .description("Your cloud in its ring, with where you are in your cycle today.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

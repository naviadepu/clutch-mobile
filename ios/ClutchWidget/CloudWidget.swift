import SwiftUI
import WidgetKit

struct CloudEntry: TimelineEntry {
    let date: Date
    let moment: MascotMoment
    /// Her period's due and not logged: show the "Period started" button.
    var offersStart = false
    /// She tapped it and the app hasn't opened since.
    var justLogged = false

    init(date: Date, moment: MascotMoment, snapshot: CycleSnapshot? = nil) {
        self.date = date
        self.moment = moment
        if let snapshot {
            offersStart = snapshot.offersPeriodStart.contains(CycleSnapshot.dayKey(for: date))
            justLogged = PeriodRequests.hasPending(on: date)
        }
    }
}

struct CloudProvider: TimelineProvider {
    func placeholder(in context: Context) -> CloudEntry {
        CloudEntry(date: .now, moment: MascotMoment(scene: .walk, line: MascotScene.walk.line, caption: "Day 12 \u{b7} period in 16 days", hasFlower: false))
    }

    func getSnapshot(in context: Context, completion: @escaping (CloudEntry) -> Void) {
        completion(entry(at: .now))
    }

    /// One entry now and one at every scene change through tomorrow; then
    /// WidgetKit asks again.
    func getTimeline(in context: Context, completion: @escaping (Timeline<CloudEntry>) -> Void) {
        let now = Date.now
        let snapshot = CycleSnapshot.load()
        let dates = [now] + MascotMoment.changeTimes(from: now)
        let entries = dates.map { CloudEntry(date: $0, moment: MascotMoment.make(at: $0, snapshot: snapshot), snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .after(dates.last ?? now.addingTimeInterval(3600))))
    }

    private func entry(at date: Date) -> CloudEntry {
        let snapshot = CycleSnapshot.load()
        return CloudEntry(date: date, moment: MascotMoment.make(at: date, snapshot: snapshot), snapshot: snapshot)
    }
}

struct CloudWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CloudEntry

    var body: some View {
        Group {
            switch family {
            case .systemMedium: medium
            case .accessoryRectangular: rectangular
            default: small
            }
        }
        .widgetURL(URL(string: "clutch://\(entry.moment.route)"))
        // The cloud's palette is made for light; it stays that way in Dark Mode.
        .environment(\.colorScheme, .light)
    }

    private var scene: some View {
        MascotSceneView(scene: entry.moment.scene, hasFlower: entry.moment.hasFlower, sparkle: entry.moment.sparkle)
    }

    private var small: some View {
        scene
            .overlay(alignment: .bottomLeading) {
                Text(entry.moment.line)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(CloudPalette.ink)
                    .lineLimit(2)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .padding(8)
            }
            .overlay(alignment: .topTrailing) {
                if entry.offersStart {
                    Button(intent: LogPeriodStartIntent()) {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(CloudPalette.period, in: Circle())
                            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("My period started")
                    .padding(8)
                } else if entry.justLogged {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(CloudPalette.period)
                        .frame(width: 26, height: 26)
                        .background(.white.opacity(0.85), in: Circle())
                        .padding(8)
                        .accessibilityLabel("Period logged")
                }
            }
            .containerBackground(for: .widget) { Color.clear }
    }

    private var medium: some View {
        HStack(spacing: 0) {
            scene
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 6) {
                if let caption = entry.moment.caption {
                    Text(caption.uppercased())
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(1.1)
                        .foregroundStyle(CloudPalette.matcha)
                }
                Text(entry.moment.line)
                    .font(.system(size: 15, weight: .semibold, design: .serif))
                    .foregroundStyle(CloudPalette.ink)
                    .lineLimit(4)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if entry.offersStart {
                    Button(intent: LogPeriodStartIntent()) {
                        Label("My period started", systemImage: "drop.fill")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(CloudPalette.period, in: Capsule())
                    }
                    .buttonStyle(.plain)
                } else if entry.justLogged {
                    Text("Period logged \u{2713} Open to add flow")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(CloudPalette.ink.opacity(0.7))
                } else {
                    Text(entry.moment.hasFlower ? "Logged today \u{2713}" : "Tap to log today")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(CloudPalette.ink.opacity(0.6))
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(red: 0.98, green: 0.96, blue: 0.94))
        }
        .containerBackground(for: .widget) { Color.clear }
    }

    private var rectangular: some View {
        HStack(spacing: 6) {
            Image(systemName: entry.moment.scene == .drizzle ? "cloud.drizzle.fill" : "cloud.fill")
                .font(.title3)
            VStack(alignment: .leading, spacing: 1) {
                if let caption = entry.moment.caption {
                    Text(caption).font(.caption2.weight(.semibold))
                }
                Text(entry.moment.line).font(.caption2).lineLimit(2)
            }
        }
        .containerBackground(for: .widget) { Color.clear }
    }
}

struct CloudWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ClutchShared.widgetKind, provider: CloudProvider()) { entry in
            CloudWidgetView(entry: entry)
        }
        .configurationDisplayName("Clutch cloud")
        .description("Your little cloud, going about its day and keeping an eye on your cycle.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

@main
struct ClutchWidgetBundle: WidgetBundle {
    var body: some Widget {
        CloudWidget()
    }
}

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

    private var ink: Color { entry.moment.scene.isDark ? .white : CloudPalette.ink }

    /// The picture edge to edge, with a few words in the top corner.
    private var small: some View {
        MascotSceneView(scene: entry.moment.scene, hasFlower: entry.moment.hasFlower, sparkle: entry.moment.sparkle, hidesCorner: entry.offersStart || entry.justLogged)
            .overlay(alignment: .topLeading) {
                Text(entry.moment.line)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 96, alignment: .leading)
                    .padding(.leading, 14)
                    .padding(.top, 13)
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
                    .padding(10)
                } else if entry.justLogged {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(CloudPalette.period)
                        .frame(width: 26, height: 26)
                        .background(.white.opacity(0.85), in: Circle())
                        .padding(10)
                        .accessibilityLabel("Period logged")
                }
            }
            .containerBackground(for: .widget) { Color.clear }
    }

    /// One wide picture: words on the left, the cloud and pup on the right.
    private var medium: some View {
        MascotSceneView(scene: entry.moment.scene, hasFlower: entry.moment.hasFlower, sparkle: entry.moment.sparkle, leavesRoomForWords: true)
            .overlay(alignment: .leading) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(entry.moment.line)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .lineLimit(4)
                        .minimumScaleFactor(0.75)
                    if let caption = entry.moment.caption {
                        Text(caption)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .opacity(0.85)
                    }
                    if entry.offersStart {
                        Button(intent: LogPeriodStartIntent()) {
                            Label("Period started", systemImage: "drop.fill")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 11)
                                .frame(height: 32)
                                .background(Color(hex: 0xD42E6C), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                    } else if entry.justLogged {
                        Label("Period logged", systemImage: "checkmark")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                    }
                }
                .foregroundStyle(ink)
                .frame(width: 140, alignment: .leading)
                .padding(.leading, 18)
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
        .configurationDisplayName("Cloud\u{2019}s day")
        .description("See what your cloud and her pup are up to. It changes through the day.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

@main
struct ClutchWidgetBundle: WidgetBundle {
    var body: some Widget {
        CloudWidget()
        CycleCloudWidget()
    }
}

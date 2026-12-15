import SwiftUI
import UIKit

@main
struct ClutchApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var router = AppRouter.shared

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                #if DEBUG
                if let route = DebugLaunch.openRoute {
                    FeatureScreen(route: route)
                } else if DebugLaunch.mascotGallery {
                    DebugMascotGallery()
                } else if DebugLaunch.requestScreen {
                    RequestView(locations: DebugLaunch.sampleSpots ? ProductLocation.samples : ProductLocationStore.all)
                } else if DebugLaunch.cardGallery {
                    DebugCardGallery()
                } else if DebugLaunch.recap {
                    CycleRecapView()
                } else if DebugLaunch.details {
                    DetailsView()
                } else if DebugLaunch.widgetTutorial {
                    WidgetTutorialView()
                } else if DebugLaunch.nameScreen {
                    NameEntryView()
                } else if let step = DebugLaunch.question {
                    DebugQuestionScreen(step: step)
                } else if DebugLaunch.finishedGarden || DebugPhaseCase.isOn {
                    GardenView()
                } else {
                    LandingView()
                }
                #else
                LandingView()
                #endif
            }
            // A new session (after deleting her data) starts from the top.
            .id(router.session)
            .onOpenURL { AppRouter.shared.handle($0) }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                HealthSync.shared.syncIfConnected()
                PeriodEditor.applyWidgetRequests()
                // A new day or an app update can change what the widget should say.
                WidgetBridge.setNeedsRefresh()
            }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseBootstrap.configure()
        #if DEBUG
        _ = DebugLaunch.demoHistory
        DebugPhaseCase.installIfAsked()
        #endif
        WidgetBridge.refresh()
        return true
    }
}

#if DEBUG
/// Launch with `-finishedGarden` to open straight onto the Garden with
/// today's deck already answered — for checking the bouquet screen without
/// going through onboarding. Add `-showShare` to open the share card too.
enum DebugLaunch {
    static let showShare = ProcessInfo.processInfo.arguments.contains("-showShare")
    /// `-recap` opens the "your cycle" recap on its own.
    static let recap = ProcessInfo.processInfo.arguments.contains("-recap")
    /// `-walkthrough` shows the cloud's home-screen tour again.
    static let walkthrough = ProcessInfo.processInfo.arguments.contains("-walkthrough")
    /// `-walkthrough -walkthroughStep 3` opens that tip first.
    static let walkthroughStep: Int = ProcessInfo.processInfo.arguments
        .firstIndex(of: "-walkthroughStep")
        .flatMap { i in ProcessInfo.processInfo.arguments.dropFirst(i + 1).first.flatMap { Int($0) } } ?? 0

    /// `-requestScreen` opens the Request screen on its own; add
    /// `-sampleSpots` to fill it with stand-in locations.
    static let requestScreen = ProcessInfo.processInfo.arguments.contains("-requestScreen")
    static let sampleSpots = ProcessInfo.processInfo.arguments.contains("-sampleSpots")

    /// `-cardGallery` shows every kind of deck card, for checking layout.
    static let cardGallery = ProcessInfo.processInfo.arguments.contains("-cardGallery")

    /// `-mascotGallery` shows the widget cloud's scenes at widget sizes;
    /// `-galleryPage N` picks which four.
    static let mascotGallery = ProcessInfo.processInfo.arguments.contains("-mascotGallery")

    /// `-open tracker` (or cloud, hard-time, cravings, wind-down) opens
    /// that screen on its own.
    static let openRoute: AppRouter.Route? = ProcessInfo.processInfo.arguments
        .firstIndex(of: "-open")
        .flatMap { AppRouter.Route(rawValue: ProcessInfo.processInfo.arguments[$0 + 1]) }

    /// `-details` opens "See full details" on its own. Add `-sampleHistory`
    /// to first replace every saved log with four logged cycles of sample
    /// data (pre-period lows), for checking the full version of the page.
    static let details: Bool = {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-sampleHistory") { DebugSampleHistory.install() }
        return arguments.contains("-details")
    }()

    /// `-widgetTutorial` opens how to add the widget, on its own.
    static let widgetTutorial = ProcessInfo.processInfo.arguments.contains("-widgetTutorial")

    /// `-nameScreen` opens the scribble-your-name page on its own.
    static let nameScreen = ProcessInfo.processInfo.arguments.contains("-nameScreen")

    /// `-question3` opens that onboarding question on its own.
    static let question: Int? = ProcessInfo.processInfo.arguments
        .first { $0.hasPrefix("-question") }
        .flatMap { Int($0.dropFirst("-question".count)) }

    /// `-demoHistory` (for recording the demo video) fills in four past
    /// cycles of logs ending yesterday but leaves onboarding and today's
    /// cards to do, so the walkthrough starts fresh and ends on a full
    /// details page.
    static let demoHistory: Bool = {
        guard ProcessInfo.processInfo.arguments.contains("-demoHistory") else { return false }
        DebugSampleHistory.install(includingToday: false)
        return true
    }()

    static let finishedGarden: Bool = {
        guard ProcessInfo.processInfo.arguments.contains("-finishedGarden") else { return false }
        var log = DayLogStore.loadOrCreate(for: Date())
        guard !log.completed else { return true }
        log.flow = .medium
        log.mood = 2
        log.energy = 3
        log.symptoms = ["low", "cramps", "bloating"]
        log.skipped = Symptom.catalog.map(\.id).filter { !log.symptoms.contains($0) }
        log.planted = 6
        log.completed = true
        DayLogStore.save(log)
        return true
    }()
}
#endif

#if DEBUG
/// One onboarding question, opened directly by `-questionN`.
struct DebugQuestionScreen: View {
    let step: Int

    var body: some View {
        if step == 1 {
            NameEntryView()
        } else {
            let steps = OnboardingPlan.Step.allCases
            OnboardingFlow(signature: nil, startAt: steps[min(max(step - 2, 0), steps.count - 1)], ready: step - 2 >= steps.count)
        }
    }
}
#endif

#if DEBUG
/// Every kind of deck card at its real size, two to a screen;
/// `-galleryPage N` picks which two.
struct DebugCardGallery: View {
    private let page = ProcessInfo.processInfo.arguments
        .firstIndex(of: "-galleryPage")
        .flatMap { Int(ProcessInfo.processInfo.arguments[$0 + 1]) } ?? 0

    private var cards: [AnyView] {
        [
            AnyView(LevelCard(word: "mood", aura: 0, question: "How's your mood today?", titles: LevelScale.moodTitles, icon: { AnyView(FuzzyCloud(face: .mood($0), paws: false).frame(width: 46).accessibilityHidden(true)) }) { _ in }),
            AnyView(LevelCard(word: "energy", aura: 1, question: "How's your energy today?", titles: LevelScale.energyTitles, icon: { LogIcon.image(LogIcon.energy($0), size: 15) }) { _ in }),
            AnyView(ChipsCard(symptoms: Symptom.catalog) { _ in }),
            AnyView(FlowCard(onPick: { _ in }, onEnded: {})),
            AnyView(HelpedCard(question: "Yesterday was rough. What helped?", options: Helper.options + [.nothingReally]) { _ in }),
        ]
    }

    var body: some View {
        let all = cards
        VStack(spacing: 24) {
            ForEach(Array(all.indices.dropFirst(page * 2).prefix(2)), id: \.self) { i in
                all[i].frame(height: 300)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AuraBackground())
    }
}

/// `-phaseCase <name>` replaces every saved log with one situation the
/// cycle screens have to handle, then opens as usual (add `-open tracker`,
/// `-recap` or `-details`, or nothing for home).
enum DebugPhaseCase: String, CaseIterable {
    case logged, assumed, follicular, ovulation, luteal, late, pill, implant, irregular, unknown, gap, none

    static let isOn = ProcessInfo.processInfo.arguments.contains("-phaseCase")

    static func installIfAsked() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let i = arguments.firstIndex(of: "-phaseCase"), arguments.indices.contains(i + 1),
              let which = DebugPhaseCase(rawValue: arguments[i + 1]) else { return }
        which.install()
    }

    /// Cycle day today, and the cycles before it, oldest first.
    private var shape: (day: Int, cycles: [Int]) {
        switch self {
        case .logged: (2, [29, 28, 30])
        case .assumed: (4, [29, 28, 30])
        case .follicular: (9, [29, 28, 30])
        case .ovulation, .pill: (15, [29, 28, 30])
        case .luteal: (25, [29, 28, 30])
        case .late: (34, [29, 28, 30])
        case .irregular: (18, [24, 38, 29, 41])
        case .implant, .unknown: (12, [])
        case .gap: (75, [29, 28, 30])
        case .none: (0, [])
        }
    }

    private func install() {
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("garden.log.") { defaults.removeObject(forKey: key) }
        Walkthrough.isDone = true
        WidgetTutorial.markShown()
        SuggestionStore.save(SuggestionFeedback())
        var profile = CycleProfile()
        profile.ageRange = .eighteenToTwentyFour
        profile.onboardingComplete = true
        if self == .pill { profile.birthControl = .pillPatchOrRing }
        if self == .implant { profile.birthControl = .implantOrShot }
        defer { profile.save() }
        guard self != .none else { return }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var start = calendar.date(byAdding: .day, value: 1 - shape.day - shape.cycles.reduce(0, +), to: today)!
        for length in shape.cycles + [nil as Int?] {
            for d in 0..<5 {
                let date = calendar.date(byAdding: .day, value: d, to: start)!
                // "assumed": the last two days of this period aren't logged.
                guard date <= today, !(self == .assumed && length == nil && d >= 2) else { break }
                var log = DayLog(date: date, seed: d)
                log.flow = d < 2 ? .heavy : .light
                log.periodStarted = d == 0
                DayLogStore.save(log)
            }
            if let length { start = calendar.date(byAdding: .day, value: length, to: start)! }
        }
        profile.lastPeriodStart = start
    }
}

/// Four logged 28-day cycles ending today: low and anxious the four days
/// before each period, cramps on the first two days, a heating pad after.
enum DebugSampleHistory {
    static func install(includingToday: Bool = true) {
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("garden.log.") {
            defaults.removeObject(forKey: key)
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let first = calendar.date(byAdding: .day, value: -(28 * 4 + 25), to: today)!
        // Without today, also leave a missed day ten days back, so the
        // streak reads like a real person's rather than every day since.
        let skipped: Set<Int> = includingToday ? [] : [28 * 4 + 15]
        for i in 0...(28 * 4 + 25) where (includingToday || i < 28 * 4 + 25) && !skipped.contains(i) {
            let date = calendar.date(byAdding: .day, value: i, to: first)!
            let cycleDay = i % 28 + 1
            var log = DayLog(date: date, seed: i * 7919)
            log.flow = cycleDay <= 5 ? .medium : .noFlow
            log.mood = 4
            log.energy = (8...14).contains(cycleDay) ? 5 : 3
            if cycleDay >= 25 || cycleDay == 1 {
                log.symptoms = ["anxious", "low"]
                log.mood = 2
            }
            if cycleDay <= 2 { log.symptoms.append("cramps") }
            if cycleDay == 3 || cycleDay == 26 { log.helpedNextDay = [Helper.heatingPad.rawValue, Helper.rest.rawValue] }
            log.answeredCards = ["mood", "energy", "chips"]
            log.planted = 3
            log.completed = true
            DayLogStore.save(log)
        }
        var profile = CycleProfile.load() ?? CycleProfile()
        profile.lastPeriodStart = calendar.date(byAdding: .day, value: 28 * 4, to: first)
        profile.onboardingComplete = includingToday
        profile.save()
    }
}
#endif

#if DEBUG
/// The cloud's scenes as small widgets, six to a screen.
struct DebugMascotGallery: View {
    private let page = ProcessInfo.processInfo.arguments
        .firstIndex(of: "-galleryPage")
        .flatMap { Int(ProcessInfo.processInfo.arguments[$0 + 1]) } ?? 0

    var body: some View {
        let scenes = Array(MascotScene.allCases.dropFirst(page * 6).prefix(6))
        LazyVGrid(columns: [GridItem(.fixed(170)), GridItem(.fixed(170))], spacing: 16) {
            ForEach(scenes) { scene in
                MascotSceneView(scene: scene)
                    .frame(width: 170, height: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        Text(scene.line).font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(scene.isDark ? .white : CloudPalette.ink).frame(maxWidth: 96, alignment: .leading).padding(14)
                    }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.cream)
    }
}
#endif

import XCTest
@testable import Clutch

final class MascotScheduleTests: XCTestCase {
    private let calendar = Calendar.current

    private func at(_ hour: Int, daysFromNow: Int = 0) -> Date {
        let day = calendar.date(byAdding: .day, value: daysFromNow, to: calendar.startOfDay(for: .now))!
        return calendar.date(bySettingHour: hour, minute: 30, second: 0, of: day)!
    }

    private func snapshot(_ kind: CycleDayState.Kind, cycleDay: Int? = 10, until: Int? = 18) -> CycleSnapshot {
        var snapshot = CycleSnapshot()
        snapshot.days[CycleSnapshot.dayKey(for: .now)] = CycleDayState(kind: kind, cycleDay: cycleDay, daysUntilPeriod: until)
        // Logged something today, so the evening goes on as usual.
        snapshot.touchedDays = [CycleSnapshot.dayKey(for: .now)]
        return snapshot
    }

    func testOrdinaryDayFollowsTheClock() {
        let s = snapshot(.normal)
        XCTAssertEqual(MascotMoment.make(at: at(7), snapshot: s).scene, .breakfast)
        XCTAssertEqual(MascotMoment.make(at: at(10), snapshot: s).scene, .walk)
        XCTAssertEqual(MascotMoment.make(at: at(19), snapshot: s).scene, .dinner)
        XCTAssertTrue([.skincare, .bath, .journal].contains(MascotMoment.make(at: at(22), snapshot: s).scene))
        XCTAssertEqual(MascotMoment.make(at: at(2), snapshot: s).scene, .sleep)
    }

    func testPeriodDaysAreCozyButNightStaysTheSame() {
        let s = snapshot(.period, cycleDay: 2, until: nil)
        XCTAssertEqual(MascotMoment.make(at: at(7), snapshot: s).scene, .cozyTea)
        XCTAssertEqual(MascotMoment.make(at: at(13), snapshot: s).scene, .hotWaterNap)
        XCTAssertTrue([.skincare, .bath, .journal].contains(MascotMoment.make(at: at(22), snapshot: s).scene))
        XCTAssertTrue(MascotMoment.make(at: at(13), snapshot: s).line.hasPrefix("Day 2."))
    }

    func testDayBeforePeriodPacksPads() {
        let moment = MascotMoment.make(at: at(10), snapshot: snapshot(.beforePeriod, cycleDay: 27, until: 1))
        XCTAssertEqual(moment.scene, .packing)
        XCTAssertEqual(moment.line, "Period likely tomorrow. Pads packed.")
        XCTAssertEqual(moment.caption, "Day 27 \u{b7} period tomorrow")
    }

    func testHardDayDrizzles() {
        XCTAssertEqual(MascotMoment.make(at: at(15), snapshot: snapshot(.hard)).scene, .drizzle)
    }

    func testUnknownDayIsOrdinary() {
        XCTAssertEqual(MascotMoment.make(at: at(10), snapshot: CycleSnapshot()).scene, .walk)
    }

    func testTimelineChangesAreAllInTheFuture() {
        let now = Date.now
        let times = MascotMoment.changeTimes(from: now)
        XCTAssertFalse(times.isEmpty)
        XCTAssertTrue(times.allSatisfy { $0 > now })
    }

    func testBridgeMarksPeriodFromOnboardingStart() {
        var profile = CycleProfile()
        profile.lastPeriodStart = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: .now))
        profile.cycleLength = 28
        let snapshot = WidgetBridge.snapshot(logs: [], profile: profile, now: .now)
        let today = snapshot.state(on: .now)
        XCTAssertEqual(today.kind, .period)
        XCTAssertEqual(today.cycleDay, 2)
        XCTAssertEqual(today.daysUntilPeriod, 27)
    }

    func testEveryOrdinarySceneComesRoundWithinAWeek() {
        let seen = Set((0..<7).flatMap { day in [7, 10, 13, 15, 18, 20, 22, 23].map { MascotMoment.usualScene(at: at($0, daysFromNow: day)) } })
        XCTAssertEqual(seen, [.breakfast, .walk, .picnic, .study, .gaming, .fetch, .guitar, .dinner, .skincare, .bath, .journal, .sleep])
    }

    // MARK: Waiting for her

    private func days(_ offsets: [Int]) -> Set<String> {
        Set(offsets.map { CycleSnapshot.dayKey(for: calendar.date(byAdding: .day, value: -$0, to: .now)!) })
    }

    func testCloudWaitsInTheEveningUntilSheChecksIn() {
        var s = snapshot(.normal)
        s.touchedDays = []
        s.loggedDays = days([1, 2, 3])
        XCTAssertNotEqual(MascotMoment.make(at: at(19), snapshot: s).scene, .waiting)
        let evening = MascotMoment.make(at: at(21), snapshot: s)
        XCTAssertEqual(evening.scene, .waiting)
        XCTAssertEqual(MascotMoment.make(at: at(23), snapshot: s).scene, .sleep)

        // Anything logged today, even without the check-in, is enough.
        s.touchedDays = days([0])
        XCTAssertNotEqual(MascotMoment.make(at: at(21), snapshot: s).scene, .waiting)
    }

    func testNoSadCloudOnHardDaysOrBeforeTheAppKnowsHer() {
        var hard = snapshot(.period, cycleDay: 2, until: nil)
        hard.touchedDays = []
        let period = MascotMoment.make(at: at(21), snapshot: hard)
        XCTAssertEqual(period.scene, .cuddle)
        XCTAssertEqual(period.line, "No rush. I'm here when you're ready.")
        XCTAssertNotEqual(MascotMoment.make(at: at(21), snapshot: CycleSnapshot()).scene, .waiting)
    }

    func testTheWidgetChangesAtEightForTheCheckIn() {
        let times = MascotMoment.changeTimes(from: at(0)).map { calendar.component(.hour, from: $0) }
        XCTAssertTrue(times.contains(MascotMoment.waitingHour))
    }

    // MARK: Ring widget

    private func engineSnapshot(daysSincePeriod: Int, birthControl: BirthControl? = nil) -> (CycleSnapshot, CycleEngine) {
        var profile = CycleProfile()
        profile.cycleLength = 28
        profile.birthControl = birthControl
        profile.lastPeriodStart = calendar.date(byAdding: .day, value: -daysSincePeriod, to: calendar.startOfDay(for: .now))
        return (WidgetBridge.snapshot(logs: [], profile: profile, now: .now), CycleEngine(logs: [], profile: profile))
    }

    func testRingWidgetSaysWhatTheAppSaysEveryDay() {
        let (snapshot, engine) = engineSnapshot(daysSincePeriod: 20)
        for offset in 0..<21 {
            let date = calendar.date(byAdding: .day, value: offset, to: .now)!
            let status = engine.status(on: date), day = snapshot.ringDay(on: date)
            XCTAssertEqual(day.name, status.ringName)
            XCTAssertEqual(day.detail, status.ringDetail)
            XCTAssertNotEqual(day.lit, "period", "a predicted period is never shown as happening")
            XCTAssertNotNil(FuzzyCloud.Face(rawValue: day.face))
        }
        XCTAssertEqual(snapshot.ringDay(on: .now).detail, "Day 21 \u{00B7} estimated")
    }

    func testRingWidgetWithNothingToGoOn() {
        XCTAssertEqual(CycleSnapshot().ringDay(on: .now), .unknown)
        let empty = WidgetBridge.snapshot(logs: [], profile: CycleProfile(), now: .now).ringDay(on: .now)
        XCTAssertNil(empty.lit)
        XCTAssertNil(empty.next)
        XCTAssertEqual(empty.note, "Log your period to start")
    }

    /// A snapshot saved by the build testers have now still opens.
    func testOlderSnapshotsWithoutARingStillLoad() throws {
        let old = Data(#"{"days":{},"loggedDays":[],"moods":{},"offersPeriodStart":[]}"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode(CycleSnapshot.self, from: old).ringDay(on: .now), .unknown)
    }

    func testStartingAPeriodFromTheWidgetMovesTheRing() {
        var (snapshot, _) = engineSnapshot(daysSincePeriod: 28)
        snapshot.startRing(on: .now)
        XCTAssertEqual(snapshot.ringDay(on: .now).detail, "Day 1 \u{00B7} logged")
        XCTAssertEqual(snapshot.ringDay(on: calendar.date(byAdding: .day, value: 1, to: .now)!).detail, "Day 2 \u{00B7} estimated")
        XCTAssertEqual(snapshot.ringDay(on: calendar.date(byAdding: .day, value: 6, to: .now)!), .unknown)
    }
}

final class WidgetOfferTests: XCTestCase {
    func testStepsThenSadTwiceDaysApartThenNothing() {
        let defaults = UserDefaults(suiteName: "WidgetOfferTests")!
        defaults.removePersistentDomain(forName: "WidgetOfferTests")
        defer { defaults.removePersistentDomain(forName: "WidgetOfferTests") }
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        func due(_ days: Double) -> WidgetTutorial? { WidgetTutorial.due(now: start.addingTimeInterval(days * 86_400), defaults: defaults) }

        XCTAssertEqual(due(0), .steps)
        WidgetTutorial.steps.markShown(now: start, defaults: defaults)
        XCTAssertEqual(due(0), .sad)
        WidgetTutorial.sad.markShown(now: start, defaults: defaults)
        XCTAssertNil(due(2))
        XCTAssertEqual(due(3), .sad)
        WidgetTutorial.sad.markShown(now: start.addingTimeInterval(3 * 86_400), defaults: defaults)
        XCTAssertNil(due(60))
    }
}

import XCTest
@testable import Clutch

/// What Clutch says about today: named phases only when there's enough to
/// go on, logged and estimated kept apart, and no invented certainty.
final class CycleStatusTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func day(_ n: Int) -> Date {
        calendar.startOfDay(for: calendar.date(byAdding: .day, value: n, to: Date(timeIntervalSince1970: 1_780_000_000))!)
    }

    private func bleed(_ n: Int, _ flow: Flow = .medium) -> DayLog {
        var log = DayLog(date: day(n), seed: n)
        log.flow = flow
        return log
    }

    /// Five logged days at the start of each cycle; the last start is the
    /// running one. Returns the engine and that start's day number.
    private func user(_ cycles: [Int], profile: CycleProfile = CycleProfile(), extra: [DayLog] = []) -> (engine: CycleEngine, start: Int) {
        let starts = cycles.reduce(into: [0]) { $0.append($0.last! + $1) }
        let logs = starts.flatMap { start in (0..<5).map { bleed(start + $0) } }
        return (CycleEngine(logs: logs + extra, profile: profile, calendar: calendar), starts.last!)
    }

    // MARK: Names

    func testPhasesHaveTheirRealNames() {
        XCTAssertEqual(CycleEngine.Phase.allCases.map(\.title), ["Period", "Follicular phase", "Estimated ovulation", "Luteal phase"])
    }

    func testPhasesThroughARegularCycle() {
        let (engine, start) = user([28, 28, 28])
        XCTAssertEqual(engine.status(on: day(start + 1)).kind, .period(day: 2, isLogged: true))
        XCTAssertEqual(engine.status(on: day(start + 7)).kind, .estimated(.follicular))
        XCTAssertEqual(engine.status(on: day(start + 13)).kind, .estimated(.ovulation))
        XCTAssertEqual(engine.status(on: day(start + 21)).kind, .estimated(.luteal))
    }

    func testOvulationFollowsHerCycleLengthNotDay14() {
        let (engine, start) = user([35, 35, 35])
        XCTAssertEqual(engine.status(on: day(start + 13)).kind, .estimated(.follicular), "day 14 of a 35-day cycle")
        XCTAssertEqual(engine.status(on: day(start + 20)).kind, .estimated(.ovulation), "day 21")
        let (short, shortStart) = user([22, 22, 22])
        XCTAssertEqual(short.status(on: day(shortStart + 13)).kind, .estimated(.luteal), "day 14 of a 22-day cycle")
    }

    // MARK: Logged or estimated

    func testUnloggedPeriodDaysAreEstimated() {
        var profile = CycleProfile()
        profile.lastPeriodStart = day(0)
        let engine = CycleEngine(logs: [], profile: profile, calendar: calendar)
        XCTAssertEqual(engine.status(on: day(0)).kind, .period(day: 1, isLogged: true), "the start date she gave")
        let third = engine.status(on: day(2))
        XCTAssertEqual(third.kind, .period(day: 3, isLogged: false))
        XCTAssertEqual(CycleStatusCopy.badge(third), "Estimated")
        XCTAssertEqual(CycleStatusCopy.explanation(third, engine: engine), "No bleeding logged today")
    }

    func testSayingNoFlowIsNotAPeriodDay() {
        var profile = CycleProfile()
        profile.lastPeriodStart = day(0)
        let engine = CycleEngine(logs: [bleed(0), bleed(1), bleed(3, .noFlow)], profile: profile, calendar: calendar)
        XCTAssertFalse(engine.isOnPeriod(day(3)))
        XCTAssertTrue(engine.isOnPeriod(day(1)))
    }

    func testEveryEstimatedPhaseSaysSo() {
        let (engine, start) = user([28, 28, 28])
        for offset in 5..<28 {
            let status = engine.status(on: day(start + offset))
            let text = CycleStatusCopy.title(status) + (CycleStatusCopy.badge(status) ?? "")
            XCTAssertTrue(text.contains("Estimated"), "day \(offset + 1): \(text)")
            XCTAssertTrue(CycleStatusCopy.line(status).lowercased().contains("estimated"))
        }
    }

    // MARK: When a phase shouldn't be named

    func testNothingLoggedYet() {
        let engine = CycleEngine(logs: [], profile: CycleProfile(), calendar: calendar)
        let status = engine.status(on: day(0))
        XCTAssertEqual(status, CycleStatus(kind: .unavailable(.noPeriodLogged), cycleDay: nil, window: nil))
        XCTAssertNil(CycleStatusCopy.window(status, engine: engine, on: day(0)))
        XCTAssertNil(CycleStatusCopy.basis(engine))
    }

    func testNotSureAboutCycleLengthIsNotTreatedAs28Days() {
        var profile = CycleProfile()
        profile.lastPeriodStart = day(0)
        let engine = CycleEngine(logs: [], profile: profile, calendar: calendar)
        let status = engine.status(on: day(13))
        XCTAssertEqual(status.kind, .unavailable(.unknownCycleLength))
        XCTAssertEqual(status.cycleDay, 14)
        XCTAssertEqual(engine.days(from: status.window!.earliest, to: status.window!.latest), 14, "a wide range")
        // One logged cycle, or telling Clutch, is enough.
        XCTAssertEqual(user([30]).engine.phaseBlocker, nil)
        profile.cycleLength = 30
        XCTAssertNil(CycleEngine(logs: [], profile: profile, calendar: calendar).phaseBlocker)
    }

    func testAWideWindowDoesntAskAboutHerPeriodForWeeks() {
        var profile = CycleProfile()
        profile.lastPeriodStart = day(0)
        let engine = CycleEngine(logs: [], profile: profile, calendar: calendar)
        XCTAssertFalse(engine.isNearPredictedPeriod(day(20)))
        XCTAssertTrue(engine.isNearPredictedPeriod(day(23)))
    }

    func testIrregularCyclesGetARangeButNoPhase() {
        let (engine, start) = user([24, 38, 29, 41])
        let status = engine.status(on: day(start + 15))
        XCTAssertEqual(status.kind, .unavailable(.irregular(days: 17)))
        XCTAssertNotNil(status.window)
        XCTAssertNil(engine.phase(for: day(start + 15)))
        XCTAssertEqual(engine.status(on: day(start)).kind, .period(day: 1, isLogged: true), "a logged period still shows")
    }

    func testHormonalBirthControlHidesPhases() {
        for method in [BirthControl.pillPatchOrRing, .hormonalIUD, .implantOrShot] {
            var profile = CycleProfile()
            profile.birthControl = method
            let (engine, start) = user([28, 28, 28], profile: profile)
            XCTAssertEqual(engine.status(on: day(start + 13)).kind, .unavailable(.hormonalBirthControl), method.rawValue)
        }
        for method in [BirthControl.none, .copperIUD, .preferNotToSay] {
            var profile = CycleProfile()
            profile.birthControl = method
            let (engine, start) = user([28, 28, 28], profile: profile)
            XCTAssertEqual(engine.status(on: day(start + 13)).kind, .estimated(.ovulation), method.rawValue)
        }
    }

    func testImplantOnlyPredictsFromHerOwnRhythm() {
        var profile = CycleProfile()
        profile.birthControl = .implantOrShot
        profile.lastPeriodStart = day(0)
        let engine = CycleEngine(logs: [], profile: profile, calendar: calendar)
        XCTAssertNil(engine.nextPeriodWindow(after: day(10)))
        XCTAssertNil(engine.nextStart(after: day(10)))
        XCTAssertFalse(engine.isNearPredictedPeriod(day(28)))
        XCTAssertEqual(engine.status(on: day(90)).kind, .unavailable(.hormonalBirthControl), "a long gap is expected")
        XCTAssertNotNil(user([28, 28, 28], profile: profile).engine.nextPeriodWindow(after: day(84 + 10)))
    }

    // MARK: Late and long gaps

    func testLateIsNotCalledLuteal() {
        let (engine, start) = user([28, 28, 28])
        let status = engine.status(on: day(start + 31))
        XCTAssertEqual(status.kind, .late(days: 3))
        XCTAssertNil(status.phase)
        XCTAssertEqual(CycleStatusCopy.window(status, engine: engine, on: day(start + 31)), "any day now")
    }

    func testALongGapAsksInsteadOfPredicting() {
        let (engine, start) = user([28, 28, 28])
        let status = engine.status(on: day(start + 75))
        XCTAssertEqual(status.kind, .unavailable(.longGap(days: 75)))
        XCTAssertNil(status.window)
    }

    func testAnOpenWindowStartsToday() {
        let (engine, start) = user([26, 30, 28])
        let today = day(start + 28)
        let status = engine.status(on: today)
        XCTAssertLessThan(status.window!.earliest, today)
        XCTAssertEqual(CycleStatusCopy.window(status, engine: engine, on: today), DetailsData.range(today, status.window!.latest))
    }

    // MARK: One prediction everywhere

    func testTheWidgetAndTheAppAgreeOnTheNextPeriod() {
        // Older cycles ran long; only the last 12 should count.
        let (engine, start) = user(Array(repeating: 36, count: 14) + Array(repeating: 28, count: 12))
        let today = day(start + 10)
        XCTAssertEqual(engine.nextStart(after: today), engine.nextPeriodWindow(after: today)?.likely)
        XCTAssertEqual(engine.predictedCycleLength, 28)
    }

    func testTheWidgetNeverShowsAPredictedPeriodAsHappening() {
        let now = Date.now
        let local = Calendar.current
        var profile = CycleProfile()
        profile.cycleLength = 28
        profile.lastPeriodStart = local.date(byAdding: .day, value: -26, to: local.startOfDay(for: now))
        let snapshot = WidgetBridge.snapshot(logs: [], profile: profile, now: now)
        for offset in 0..<21 {
            let state = snapshot.state(on: local.date(byAdding: .day, value: offset, to: now)!)
            XCTAssertNotEqual(state.kind, .period, "\(offset) days from now is only predicted")
            XCTAssertEqual(state.cycleDay, 27 + offset)
        }
        XCTAssertEqual(snapshot.state(on: local.date(byAdding: .day, value: 3, to: now)!).kind, .beforePeriod)
    }

    // MARK: Clouds

    func testEverySymptomAndPhaseHasItsOwnExpression() {
        let faces = Symptom.catalog.map { SymptomCloudPicker.face(for: $0.id) } + CycleEngine.Phase.allCases.map(\.cloud)
        XCTAssertEqual(Set(faces).count, faces.count)
        XCTAssertFalse(faces.contains(where: \.isResting))
    }

    // MARK: Copy

    func testCopyNeverPromisesOrDiagnoses() {
        let engines = [user([28, 28, 28]), user([24, 38, 29, 41]), user([])]
        for (engine, start) in engines {
            for offset in 0..<80 {
                let status = engine.status(on: day(start + offset))
                let text = (CycleStatusCopy.title(status) + " " + (CycleStatusCopy.explanation(status, engine: engine) ?? "")).lowercased()
                for word in ["you ovulated", "fertile", "safe", "you have "] { XCTAssertFalse(text.contains(word), text) }
            }
        }
    }
}

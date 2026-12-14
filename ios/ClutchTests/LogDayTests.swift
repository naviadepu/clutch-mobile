import UIKit
import XCTest
@testable import Clutch

/// The log page: what a tap stores, and what taking it back means.
final class LogDayTests: XCTestCase {
    private let calendar = Calendar.current
    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: .now))! }
    private func log() -> DayLog { DayLog(date: day(0), seed: 1) }

    // MARK: Answers

    func testNotLoggedIsNotTheSameAsNo() {
        var log = log()
        XCTAssertFalse(log.isLogged)
        XCTAssertFalse(log.answered(.body))
        log.toggleNone(.body)
        XCTAssertTrue(log.saidNone(.body))
        XCTAssertTrue(log.skipped.contains("cramps"))
        XCTAssertTrue(log.isLogged)
        XCTAssertFalse(log.answered(.feelings), "only the section she answered")
        log.toggleNone(.body)
        XCTAssertFalse(log.answered(.body))
        XCTAssertFalse(log.isLogged)
    }

    func testASymptomReplacesNoneAndKeepsOtherSections() {
        var log = log()
        log.toggleSymptom("anxious")
        log.toggleNone(.body)
        log.toggleSymptom("cramps")
        XCTAssertFalse(log.saidNone(.body))
        XCTAssertEqual(Set(log.symptoms), ["anxious", "cramps"])
        XCTAssertFalse(log.skipped.contains("cramps"))
        log.toggleNone(.body)
        XCTAssertEqual(log.symptoms, ["anxious"])
    }

    func testScalesPickOneAndTapAgainToClear() {
        var log = log()
        log.pickPain(2)
        log.pickPain(0)
        XCTAssertEqual(log.pain, 0)
        XCTAssertTrue(log.answered(.pain), "no pain is an answer")
        log.pickPain(0)
        XCTAssertNil(log.pain)
        XCTAssertEqual(log.tracked, [])
    }

    func testListsTakeSeveralOrAnExplicitNone() {
        var log = log()
        log.toggleExercise(.walk)
        log.toggleExercise(.yoga)
        XCTAssertEqual(log.exercise, ["walk", "yoga"])
        log.toggleExercise(nil)
        XCTAssertEqual(log.exercise, [], "a rest day clears the rest")
        log.toggleExercise(.run)
        log.toggleExercise(.run)
        XCTAssertNil(log.exercise)
    }

    func testSleepAndThePoorSleepSymptomAgree() {
        var log = log()
        log.pickSleep(1)
        XCTAssertTrue(log.said("poor-sleep"))
        log.pickSleep(3)
        XCTAssertFalse(log.said("poor-sleep"))
        XCTAssertTrue(log.skipped.contains("poor-sleep"))
        // Tapped on the cycle page instead.
        log.toggleSymptom("poor-sleep")
        XCTAssertEqual(log.sleepQuality, 1)
        log.pickSleep(1)
        XCTAssertNil(log.sleepQuality)
        XCTAssertFalse(log.answered(.sleep))
    }

    func testABlankNoteIsNoNoteAndNotesStayOutOfSummaries() {
        var log = log()
        log.write(note: "  \n")
        XCTAssertNil(log.note)
        log.write(note: String(repeating: "a", count: 900))
        XCTAssertEqual(log.note?.count, DetailScale.noteLimit)
        XCTAssertTrue(log.answered(.note))
        XCTAssertTrue(log.detailTitles.isEmpty)
    }

    func testEverythingSurvivesSavingAndOldLogsStillOpen() throws {
        var log = log()
        log.flow = .spotting
        log.pickPain(3); log.pickSleep(4); log.pickAppetite(1)
        log.toggleExercise(nil); log.toggleSkin(.dry); log.write(note: "hello")
        let copy = try JSONDecoder().decode(DayLog.self, from: JSONEncoder().encode(log))
        XCTAssertEqual(copy, log)
        let old = try JSONDecoder().decode(DayLog.self, from: Data(#"{"date":0,"seed":7,"version":2,"mood":4}"#.utf8))
        XCTAssertNil(old.pain)
        XCTAssertNil(old.exercise)
        XCTAssertEqual(old.mood, 4)
    }

    func testEverySymptomHasExactlyOneSection() {
        for symptom in Symptom.all {
            XCTAssertEqual(LogSection.allCases.filter { $0.symptomIDs.contains(symptom.id) }.count, 1, symptom.id)
        }
    }

    func testEveryIconExists() {
        let names = Flow.allCases.map(LogIcon.flow) + (0...3).map(LogIcon.pain) + (1...4).map(LogIcon.sleep)
            + (1...3).map(LogIcon.appetite) + (1...5).map(LogIcon.energy) + Symptom.all.map { LogIcon.symptom($0.id) }
            + (Exercise.allCases.map(\.id) + SkinChange.allCases.map(\.id) + ["rest", "clear", "pain", "sleep"]).map(LogIcon.detail)
        for name in names { XCTAssertNotNil(UIImage(systemName: name), name) }
        XCTAssertFalse(names.contains("circle"), "something fell through to the default")
    }

    // MARK: Period, on stored logs

    /// Runs with only these period days stored, then puts everything back.
    @MainActor
    private func withPeriod(startingDaysAgo start: Int, days: Int, _ test: (TrackerModel) -> Void) {
        let kept = DayLogStore.allLogs(), profile = CycleProfile.load()
        for log in kept { DayLogStore.remove(for: log.date) }
        var fresh = CycleProfile()
        fresh.lastPeriodStart = day(-start)
        fresh.save()
        for d in 0..<days {
            var log = DayLog(date: day(d - start), seed: d)
            log.flow = .medium
            log.periodStarted = d == 0
            DayLogStore.save(log)
        }
        defer {
            for log in DayLogStore.allLogs() { DayLogStore.remove(for: log.date) }
            kept.forEach(DayLogStore.save)
            (profile ?? CycleProfile()).save()
        }
        test(TrackerModel())
    }

    @MainActor
    func testSpottingNeverStartsACycle() {
        withPeriod(startingDaysAgo: 20, days: 4) { model in
            model.logFlow(.spotting, on: day(-6))
            XCTAssertEqual(model.engine.periodStarts, [day(-20)])
            XCTAssertEqual(model.mark(for: day(-6)), .none)
            XCTAssertEqual(DayLogStore.load(for: day(-6))?.flow, .spotting)
        }
    }

    @MainActor
    func testChangingFlowKeepsThePeriodAndTakingOffTheFirstDayMovesIt() {
        withPeriod(startingDaysAgo: 3, days: 4) { model in
            model.logFlow(.heavy, on: day(-2))
            XCTAssertEqual(model.engine.periodStarts, [day(-3)])
            model.logFlow(nil, on: day(-3))
            XCTAssertEqual(model.engine.periodStarts, [day(-2)])
            XCTAssertNil(DayLogStore.load(for: day(-3))?.flow)
            XCTAssertEqual(DayLogStore.load(for: day(-2))?.flow, .heavy, "her flow isn't overwritten")
        }
    }

    @MainActor
    func testTheDayBeforeJoinsThePeriod() {
        withPeriod(startingDaysAgo: 3, days: 3) { model in
            model.logFlow(.light, on: day(-4))
            XCTAssertEqual(model.engine.periodStarts, [day(-4)])
            XCTAssertEqual(DayLogStore.load(for: day(-4))?.flow, .light)
        }
    }

    @MainActor
    func testNoneEndsAnEstimatedPeriodAndFutureDaysCantBeLogged() {
        withPeriod(startingDaysAgo: 2, days: 1) { model in
            XCTAssertEqual(model.mark(for: day(0)), .assumed)
            model.logFlow(.noFlow, on: day(0))
            XCTAssertEqual(model.mark(for: day(0)), .none)
            model.logFlow(.heavy, on: day(2))
            XCTAssertNil(DayLogStore.load(for: day(2)))
        }
    }

    /// Logging cramps on the page, then doing the check-in, keeps them.
    @MainActor
    func testTheCheckInKeepsWhatOnlyTheLogPageAsks() {
        let kept = DayLogStore.load(for: .now)
        defer { if let kept { DayLogStore.save(kept) } else { DayLogStore.remove(for: .now) } }
        var log = DayLog(date: day(0), seed: 1)
        log.toggleSymptom("nausea")
        log.pickPain(2)
        DayLogStore.save(log)
        let model = GardenModel()
        model.answerChips(["cramps"])
        let after = DayLogStore.load(for: .now)
        XCTAssertEqual(Set(after?.symptoms ?? []), ["cramps", "nausea"])
        XCTAssertEqual(after?.pain, 2)
    }
}

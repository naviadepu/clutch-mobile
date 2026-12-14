import XCTest
@testable import Clutch

/// "Your patterns": only what repeats, with honest counts.
final class PersonalInsightTests: XCTestCase {
    private let calendar = Calendar.current
    private let today = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_790_000_000))

    /// `cycles` full 28-day cycles, then the current one up to `cycleDay`.
    /// `edit` gets the cycle's number, its day, and that day's log.
    private func insights(cycles: Int, cycleDay: Int = 10, _ edit: (Int, Int, inout DayLog) -> Void = { _, _, _ in }) -> PersonalInsights {
        var logs: [DayLog] = []
        let total = cycles * 28 + cycleDay
        for i in 0..<total {
            var log = DayLog(date: calendar.date(byAdding: .day, value: i - total + 1, to: today)!, seed: i)
            let day = i % 28 + 1
            log.flow = day <= 5 ? .medium : .noFlow
            log.mood = 3
            log.energy = 3
            log.completed = true
            edit(i / 28, day, &log)
            logs.append(log)
        }
        return PersonalInsights(engine: CycleEngine(logs: logs, profile: CycleProfile()), date: today)
    }

    private func first(_ kind: PersonalInsight.Kind, in patterns: PersonalInsights) -> PersonalInsight? {
        patterns.all().first { $0.kind == kind }
    }

    func testNothingIsClaimedEarlyOn() {
        XCTAssertEqual(PersonalInsights(engine: CycleEngine(logs: [], profile: CycleProfile()), date: today).all(), [])
        let one = insights(cycles: 1) { _, day, log in if day >= 25 { log.symptoms = ["low"] } }
        XCTAssertEqual(one.all(), [])
        XCTAssertEqual(one.cyclesLogged, 1)
    }

    func testFlatLogsHaveNoPatternsBeyondLength() {
        XCTAssertEqual(insights(cycles: 4).all().map(\.kind), [.length])
    }

    func testSymptomsThatStartTogetherShareARowWithTheNextDate() {
        let patterns = insights(cycles: 4, cycleDay: 20) { _, day, log in
            if day >= 25 { log.symptoms = ["low", "anxious"] }
        }
        let timing = first(.timing, in: patterns)
        XCTAssertEqual(Set(timing?.subjects ?? []), ["low", "anxious"])
        XCTAssertEqual(timing?.detail, "Usually from about 4 days before your period.")
        XCTAssertEqual([timing?.times, timing?.outOf], [4, 4])
        // Day 20 today, so day 25 is five days off.
        let day = calendar.date(byAdding: .day, value: 5, to: today)!.formatted(.dateTime.month(.abbreviated).day())
        XCTAssertEqual(timing?.next, "May start around \(day)")
    }

    /// Her very first logged day can be mid-run; that cycle's real start
    /// later on still counts.
    func testARunCutOffByHerFirstLogStillCounts() {
        let patterns = insights(cycles: 4) { _, day, log in if day >= 25 || day == 1 { log.symptoms = ["low"] } }
        XCTAssertEqual(first(.timing, in: patterns)?.times, 4)
    }

    func testCountsOnlyTheCyclesItHappenedIn() {
        let three = insights(cycles: 4) { cycle, day, log in if cycle < 3, day == 1 { log.symptoms = ["cramps"] } }
        let cramps = first(.timing, in: three)
        XCTAssertEqual(cramps?.detail, "Usually from day 1 of your period.")
        XCTAssertEqual([cramps?.times, cramps?.outOf], [3, 4])
        XCTAssertNil(cramps?.next, "more than two weeks away")
        XCTAssertNil(first(.timing, in: insights(cycles: 4) { cycle, day, log in if cycle == 2, day == 1 { log.symptoms = ["cramps"] } }), "once isn't a pattern")
    }

    func testScatteredSymptomsAreNotATiming() {
        let days = [3, 12, 20, 26]
        XCTAssertNil(first(.timing, in: insights(cycles: 4) { cycle, day, log in if cycle < 4, day == days[cycle] { log.symptoms = ["headache"] } }))
    }

    func testEnergyWeekNeedsARealGap() {
        let clear = first(.energy, in: insights(cycles: 3) { _, day, log in log.energy = (8...14).contains(day) ? 5 : 3 })
        XCTAssertEqual(clear?.title, "More energy in week 2")
        XCTAssertEqual(clear?.times, 3)
        XCTAssertEqual(clear?.next, "May be around now")
        XCTAssertNil(first(.energy, in: insights(cycles: 3) { _, day, log in log.energy = day == 9 ? 4 : 3 }))
    }

    func testSleepComparesDaysSheAnsweredOnly() {
        let linked = insights(cycles: 0, cycleDay: 12) { _, day, log in
            log.pickSleep(day.isMultiple(of: 2) ? 1 : 4)
            log.energy = day.isMultiple(of: 2) ? 2 : 4
        }
        XCTAssertEqual(first(.sleep, in: linked)?.times, 6)
        let few = insights(cycles: 0, cycleDay: 12) { _, day, log in
            if day <= 3 { log.pickSleep(1); log.energy = 1 } else if day <= 9 { log.pickSleep(4) }
        }
        XCTAssertNil(first(.sleep, in: few))
        // No answer about exercise is not a rest day.
        XCTAssertNil(first(.movement, in: insights(cycles: 0, cycleDay: 12) { _, day, log in if day > 6 { log.exercise = ["walk"]; log.mood = 5 } }))
    }

    func testPairsNeedToComeTogetherMoreThanChance() {
        let pair = insights(cycles: 0, cycleDay: 14) { _, day, log in
            log.skipped = ["cravings"]
            if [2, 6, 9, 13].contains(day) { log.symptoms = ["headache", "poor-sleep"] }
        }
        XCTAssertEqual(first(.together, in: pair)?.times, 4)
        let always = insights(cycles: 0, cycleDay: 14) { _, _, log in log.symptoms = ["headache", "poor-sleep"] }
        XCTAssertNil(first(.together, in: always), "both every day says nothing about each other")
    }

    func testNeverMoreThanFourAndUniqueIDs() {
        let busy = insights(cycles: 5, cycleDay: 22) { _, day, log in
            if day >= 25 { log.symptoms = ["low", "anxious"] }
            if day <= 2 { log.symptoms = ["cramps"]; log.helpedNextDay = ["heating-pad"] }
            log.energy = (8...14).contains(day) ? 5 : 3
            log.pickSleep(day.isMultiple(of: 2) ? 1 : 4)
        }.all()
        XCTAssertEqual(busy.count, PersonalInsights.limit)
        XCTAssertEqual(Set(busy.map(\.id)).count, busy.count)
    }

    func testTwoYearsOfLogsStayQuick() {
        let start = Date()
        _ = insights(cycles: 26) { _, day, log in if day >= 25 { log.symptoms = ["low"] } }.all()
        XCTAssertLessThan(Date().timeIntervalSince(start), 1.5)
    }
}

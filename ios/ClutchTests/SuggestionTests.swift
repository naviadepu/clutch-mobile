import UIKit
import XCTest
@testable import Clutch

/// The rules behind "what might help today".
final class SuggestionTests: XCTestCase {
    private let calendar = Calendar.current
    private let today = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_790_000_000))
    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today)! }

    /// Three past 28-day cycles with the last period `started` days ago.
    private func picker(started: Int = 12, goals: [HelpGoal]? = nil, feedback: SuggestionFeedback = .init(),
                        history: (inout [DayLog]) -> Void = { _ in }, _ edit: ((inout DayLog) -> Void)? = nil) -> SuggestionEngine {
        var logs: [DayLog] = []
        for cycle in 0...3 {
            for d in 0..<5 where d <= started || cycle > 0 {
                var log = DayLog(date: day(-started - cycle * 28 + d), seed: d)
                log.flow = .medium
                log.periodStarted = d == 0
                logs.append(log)
            }
        }
        history(&logs)
        if let edit {
            var log = logs.first { $0.date == today } ?? DayLog(date: today, seed: 9)
            logs.removeAll { $0.date == today }
            edit(&log)
            logs.append(log)
        }
        var profile = CycleProfile()
        profile.goals = goals
        return SuggestionEngine(engine: CycleEngine(logs: logs, profile: profile), date: today, feedback: feedback)
    }

    private func ids(_ picker: SuggestionEngine) -> [String] { picker.suggestions().map(\.id) }

    func testNothingLoggedMeansNoHealthIdeasWhateverThePhase() {
        for started in [1, 8, 14, 20] {
            let picker = picker(started: started)
            XCTAssertFalse(picker.knowsToday)
            XCTAssertEqual(ids(picker), [], "day \(started + 1)")
        }
        XCTAssertEqual(ids(picker { $0.nothingToday = true }), [])
    }

    func testTheSameAnswersGetTheSameIdeasInAnyPhase() {
        let edit: (inout DayLog) -> Void = { $0.pickEnergy(5); $0.pickMood(4) }
        XCTAssertEqual(ids(picker(started: 1, edit)), ["workout"])
        XCTAssertEqual(ids(picker(started: 14, edit)), ["workout"])
    }

    /// The example in the brief.
    func testLowEnergyPoorSleepAndCrampsGetGentleIdeas() {
        let picker = picker(started: 14) { $0.pickEnergy(1); $0.pickSleep(1); $0.toggleSymptom("cramps") }
        let ideas = picker.suggestions()
        XCTAssertEqual(ideas.count, 3)
        XCTAssertFalse(ideas.contains { $0.id == "workout" })
        XCTAssertEqual(ideas.first?.id, "warmth")
        XCTAssertTrue(ideas.contains { $0.id == "wind-down" })
        XCTAssertTrue(ideas.contains { $0.id == "steady-meals" })
        XCTAssertEqual(ideas.first?.why, "You logged cramps, low energy and poor sleep.")
    }

    func testPainIsOnlyAReasonForIdeasAboutPain() {
        let ideas = picker { $0.toggleSymptom("cramps"); $0.pickPain(3); $0.pickSleep(1) }.suggestions()
        XCTAssertEqual(ideas.first { $0.id == "warmth" }?.why, "You logged cramps, severe pain and poor sleep.")
        XCTAssertEqual(ideas.first { $0.id == "wind-down" }?.why, "You logged poor sleep.")
    }

    func testOneIdeaOfEachKindAndNeverMoreThanThree() {
        let ideas = picker(started: 26) { log in
            Symptom.all.forEach { log.toggleSymptom($0.id) }
            log.pickEnergy(1); log.pickMood(1); log.pickPain(2)
        }.suggestions()
        XCTAssertEqual(ideas.count, SuggestionEngine.limit)
        XCTAssertEqual(Set(ideas.map(\.kind)).count, ideas.count)
    }

    func testNoMovementWithSeverePainARestDayOrOnceShesMoved() {
        XCTAssertFalse(ids(picker { $0.toggleSymptom("cramps"); $0.pickPain(3) }).contains("gentle-walk"))
        XCTAssertFalse(ids(picker { $0.pickMood(1); $0.toggleExercise(nil) }).contains("gentle-walk"))
        XCTAssertFalse(ids(picker { $0.pickMood(1); $0.toggleExercise(.yoga) }).contains("gentle-walk"))
        XCTAssertTrue(ids(picker { $0.pickMood(1) }).contains("gentle-walk"))
    }

    func testWhatHelpedHerBeforeComesFirst() {
        let history: (inout [DayLog]) -> Void = { logs in
            for i in logs.indices where self.calendar.isDate(logs[i].date, inSameDayAs: self.day(-40)) || self.calendar.isDate(logs[i].date, inSameDayAs: self.day(-68)) {
                logs[i].symptoms = ["cramps"]
                logs[i].helpedNextDay = ["heating-pad"]
            }
        }
        let ideas = picker(history: history) { $0.toggleSymptom("cramps") }.suggestions()
        XCTAssertEqual(ideas.first?.id, "again-heating-pad")
        XCTAssertEqual(ideas.first?.why, "It helped 2 times when you logged cramps.")
        XCTAssertFalse(ideas.contains { $0.id == "warmth" }, "not said twice")
    }

    func testAPeriodComingUpShowsWithoutALogAndOnlyNearby() {
        XCTAssertEqual(ids(picker(started: 25)), ["pack"])
        XCTAssertEqual(ids(picker(started: 15)), [])
        XCTAssertEqual(ids(picker(started: 1)), [])
    }

    func testNotForMeHidesForAMonthAndHelpedRanksHigher() {
        let edit: (inout DayLog) -> Void = { $0.toggleSymptom("cramps") }
        var feedback = SuggestionFeedback(hidden: ["warmth": day(-3)])
        XCTAssertFalse(ids(picker(feedback: feedback, edit)).contains("warmth"))
        feedback.hidden["warmth"] = day(-31)
        XCTAssertTrue(ids(picker(feedback: feedback, edit)).contains("warmth"))
        let liked = SuggestionFeedback(helped: ["gentle-walk": [day(-1), day(-2), day(-3)]])
        XCTAssertEqual(ids(picker(feedback: liked, edit)).first, "gentle-walk")
    }

    func testCareNotesAreSeparateAndCantBeHidden() {
        let severe = picker(feedback: SuggestionFeedback(hidden: ["severe-pain": today])) { $0.pickPain(3) }
        XCTAssertEqual(severe.careNotes().map(\.id), ["severe-pain"])
        XCTAssertEqual(picker { $0.pickPain(2) }.careNotes(), [])

        let long: (inout [DayLog]) -> Void = { logs in
            for d in 5...8 {
                var log = DayLog(date: self.day(-8 + d), seed: d)
                log.flow = .light
                logs.append(log)
            }
        }
        XCTAssertEqual(picker(started: 8, history: long).careNotes().map(\.title), ["9 days of bleeding"])
        XCTAssertEqual(picker(started: 4).careNotes(), [])

        let low: (inout [DayLog]) -> Void = { logs in
            for d in 1...4 {
                var log = DayLog(date: self.day(-d), seed: d)
                log.symptoms = ["low"]
                logs.append(log)
            }
        }
        XCTAssertEqual(picker(history: low) { $0.toggleSymptom("low") }.careNotes().first?.phone, "988")
    }

    func testEveryReasonIsTrueAndEveryHealthIdeaHasASource() {
        for symptom in Symptom.all {
            for idea in picker({ $0.toggleSymptom(symptom.id) }).suggestions() {
                XCTAssertNotEqual(idea.why, "From what you logged today.", "\(symptom.id): \(idea.id)")
                XCTAssertNotNil(idea.source, idea.id)
                XCTAssertNotNil(UIImage(systemName: idea.symbol), idea.symbol)
                XCTAssertNotEqual(idea.symbol, "sparkles", idea.id)
            }
        }
        XCTAssertTrue(Source.all.allSatisfy { $0.url.scheme == "https" })
    }

    func testLateReasonsPutHerLogsFirstAndOnlyShowWhenLate() {
        XCTAssertEqual(picker(started: 20).engine.lateReasons(on: today), [])
        let plain = picker(started: 36).engine.lateReasons(on: today)
        XCTAssertEqual(plain.map(\.id), ["estimate", "stress", "pregnancy", "body", "health"])
        XCTAssertFalse(plain.contains(where: \.isHers), "nothing in her logs explains it")
        let stressed = picker(started: 36) { $0.toggleSymptom("stressed") }.engine.lateReasons(on: today)
        XCTAssertEqual(stressed.first?.detail, "You logged feeling stressed on 1 day this cycle.")
        XCTAssertTrue(plain.allSatisfy { UIImage(systemName: $0.symbol) != nil })
    }
}

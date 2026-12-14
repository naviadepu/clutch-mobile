import XCTest

/// The phase names and the logged/estimated split, used the way she would:
/// from home into Cycle, confirming a day, undoing it, and saying she's on
/// birth control. `-phaseCase` replaces the app's saved logs.
final class CycleStatusUITests: XCTestCase {
    private func launch(_ phaseCase: String, _ more: String...) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-phaseCase", phaseCase] + more
        app.launch()
        return app
    }

    private func text(_ app: XCUIApplication, containing part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    /// Along the page's margin, so the swipe never lands on a control.
    private func scrollToEnd(_ app: XCUIApplication) {
        for _ in 0..<5 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.75))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.1)))
        }
    }

    func testHomeNamesThePhaseAndOpensCycle() {
        let app = launch("luteal")
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Luteal phase'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        XCTAssertTrue(card.label.contains("Estimated"), card.label)
        XCTAssertTrue(card.label.contains("Next period"), card.label)
        // -phaseCase skips the landing screen, and taps in the first moment
        // after a cold launch can be dropped (the dock's too).
        sleep(2)
        card.tap()
        XCTAssertTrue(text(app, containing: "Luteal, day 25, Estimated").waitForExistence(timeout: 5))
        // A phase tile lights its phase on the ring; Learn more opens its page.
        let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ovulation:'")).firstMatch
        XCTAssertTrue(tile.exists)
        for _ in 0..<3 where !tile.isHittable { app.swipeUp() }
        tile.tap()
        XCTAssertTrue(text(app, containing: "Ovulation, Around days").waitForExistence(timeout: 5))
        XCTAssertTrue(tile.isSelected)
        tile.tap() // Again: back to today.
        XCTAssertTrue(text(app, containing: "Luteal, day 25, Estimated").waitForExistence(timeout: 5))
        tile.tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Learn more'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Might feel, A twinge on one side, or nothing"].exists || text(app, containing: "A twinge on one side").waitForExistence(timeout: 5))
        XCTAssertTrue(text(app, containing: "An ovary lets go of an egg").waitForExistence(timeout: 5))
    }

    func testLoggingAnEstimatedDayFromTheCalendarAndUndo() {
        let app = launch("assumed", "-open", "tracker")
        XCTAssertTrue(text(app, containing: "Menstrual, day 4, Estimated").waitForExistence(timeout: 15))
        let today = app.buttons.matching(NSPredicate(format: "label CONTAINS 'period, estimated, not logged'"))
        let cell = today.element(boundBy: 1) // The second unlogged day is today.
        for _ in 0..<6 where !cell.isHittable { app.swipeUp() }
        XCTAssertEqual(today.count, 2)
        cell.tap()
        let medium = app.buttons["Medium"].firstMatch
        XCTAssertTrue(medium.waitForExistence(timeout: 5))
        medium.tap()
        XCTAssertTrue(text(app, containing: "1 saved").waitForExistence(timeout: 3))
        XCTAssertTrue(medium.isSelected)
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(text(app, containing: "Nothing logged").waitForExistence(timeout: 3))
        medium.tap()
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(cell.waitForNonExistence(timeout: 5))
        XCTAssertEqual(today.count, 1)
    }

    /// Several answers, another day, and back: each day keeps its own.
    func testLogTodayAndAnEarlierDay() {
        let app = launch("luteal", "-open", "log")
        XCTAssertTrue(app.buttons["Great"].firstMatch.waitForExistence(timeout: 15))
        app.buttons["Great"].firstMatch.tap()
        let cramps = app.buttons["Cramps"].firstMatch
        for _ in 0..<4 where !cramps.isHittable { app.swipeUp() }
        cramps.tap()
        XCTAssertTrue(text(app, containing: "2 saved").waitForExistence(timeout: 3))
        let earlier = app.buttons["Earlier week"].firstMatch
        for _ in 0..<5 where !earlier.isHittable { app.swipeDown(velocity: .slow) }
        earlier.tap()
        XCTAssertTrue(text(app, containing: "Nothing logged").waitForExistence(timeout: 3))
        app.buttons["Later week"].firstMatch.tap()
        XCTAssertTrue(text(app, containing: "2 saved").waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Great"].firstMatch.isSelected)
    }

    /// Write, Done, read it back, edit it, undo, and find it after a relaunch.
    func testWritingReadingAndEditingANote() {
        let app = launch("luteal", "-open", "log")
        XCTAssertTrue(app.buttons["Great"].firstMatch.waitForExistence(timeout: 15))
        let field = app.descendants(matching: .any)["note-field"].firstMatch
        scrollToEnd(app)
        field.tap()
        field.typeText("Slept badly")
        app.buttons["Save note"].firstMatch.tap()
        let saved = { (words: String) in self.text(app, containing: "Your note: \(words)") }
        XCTAssertTrue(saved("Slept badly").waitForExistence(timeout: 5))
        XCTAssertTrue(text(app, containing: "1 saved").waitForExistence(timeout: 3))
        XCTAssertFalse(app.keyboards.firstMatch.exists)

        app.buttons["Edit note"].firstMatch.tap()
        field.typeText(", walked home")
        app.buttons["Save note"].firstMatch.tap()
        XCTAssertTrue(saved("Slept badly, walked home").waitForExistence(timeout: 3))
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(saved("Slept badly").waitForExistence(timeout: 3))
        XCTAssertFalse(saved("Slept badly, walked home").exists)

        app.launchArguments = ["-open", "log"]
        app.launch()
        XCTAssertTrue(app.buttons["Great"].firstMatch.waitForExistence(timeout: 15))
        scrollToEnd(app)
        XCTAssertTrue(saved("Slept badly").exists)
    }

    func testSayingShesOnThePillStopsPhaseGuesses() {
        let app = launch("ovulation", "-open", "tracker")
        XCTAssertTrue(text(app, containing: "Ovulation, day 15").waitForExistence(timeout: 15))
        let menu = text(app, containing: "On birth control?")
        for _ in 0..<3 where !menu.isHittable { app.swipeUp() }
        menu.tap()
        let pill = app.buttons["The pill, patch, or ring"]
        XCTAssertTrue(pill.waitForExistence(timeout: 10))
        pill.tap()
        XCTAssertTrue(text(app, containing: "No phases on hormonal birth control").waitForExistence(timeout: 5))
        XCTAssertFalse(text(app, containing: "Ovulation").exists)
        XCTAssertTrue(text(app, containing: "Next period").exists)
    }
}

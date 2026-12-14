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

    func testTappingAnEstimatedDayLogsItAndUndoPutsItBack() {
        let app = launch("assumed", "-open", "tracker")
        XCTAssertTrue(text(app, containing: "Menstrual, day 4, Estimated").waitForExistence(timeout: 15))
        let today = app.buttons.matching(NSPredicate(format: "label CONTAINS 'period, estimated, not logged'"))
        let cell = today.element(boundBy: 1) // The second unlogged day is today.
        for _ in 0..<6 where !cell.isHittable { app.swipeUp() }
        XCTAssertEqual(today.count, 2)
        cell.tap()
        XCTAssertTrue(text(app, containing: "as a period day").waitForExistence(timeout: 3))
        XCTAssertEqual(today.count, 1)
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(today.element(boundBy: 1).waitForExistence(timeout: 3))
    }

    func testSayingShesOnThePillStopsPhaseGuesses() {
        let app = launch("ovulation", "-open", "tracker")
        XCTAssertTrue(text(app, containing: "Ovulation, day 15").waitForExistence(timeout: 15))
        let menu = text(app, containing: "On birth control?")
        for _ in 0..<3 where !menu.isHittable { app.swipeUp() }
        menu.tap()
        app.buttons["The pill, patch, or ring"].tap()
        XCTAssertTrue(text(app, containing: "No phases on hormonal birth control").waitForExistence(timeout: 5))
        XCTAssertFalse(text(app, containing: "Ovulation").exists)
        XCTAssertTrue(text(app, containing: "Next period").exists)
    }
}

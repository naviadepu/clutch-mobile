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

    /// The log page's own close button; the cycle page behind has one too.
    private func closeLog(_ app: XCUIApplication) {
        let close = app.buttons.matching(identifier: "Close").allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(close)
        close?.tap()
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
        tile.tap() // Again: it stays lit. Today's own tile goes back.
        XCTAssertTrue(tile.isSelected)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Luteal:'")).firstMatch.tap()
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
        XCTAssertTrue(text(app, containing: "Saves as you tap").waitForExistence(timeout: 3))
        medium.tap()
        XCTAssertFalse(app.buttons["Done"].exists)
        closeLog(app)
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
        XCTAssertTrue(text(app, containing: "Saves as you tap").waitForExistence(timeout: 3))
        app.buttons["Later week"].firstMatch.tap()
        XCTAssertTrue(text(app, containing: "2 saved").waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Great"].firstMatch.isSelected)
    }

    /// Empty space starts the check-in; buttons still do their own thing.
    func testTappingAnywhereOnHomeStartsTheCheckIn() {
        let app = launch("luteal")
        let orb = app.buttons["Start today"].firstMatch
        XCTAssertTrue(orb.waitForExistence(timeout: 15))
        sleep(2)
        app.buttons["Your profile"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Redo your name"].firstMatch.waitForExistence(timeout: 5))
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.buttons["Redo your name"].firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(orb.exists)
        // Off to the left of the orb.
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 24, dy: orb.frame.midY)).tap()
        XCTAssertTrue(orb.waitForNonExistence(timeout: 5))
    }

    /// Stopping partway and coming back: a clean start screen with no
    /// flowers behind the orb, the widget how-to step by step, and the check-in
    /// carrying on where she left it.
    func testComingBackToAHalfDoneCheckIn() {
        let app = launch("luteal")
        let orb = app.buttons["Start today"].firstMatch
        XCTAssertTrue(orb.waitForExistence(timeout: 15))
        sleep(2)
        orb.tap()
        let great = app.buttons["Great"].firstMatch
        XCTAssertTrue(great.waitForExistence(timeout: 5))
        sleep(1)
        great.tap()
        let flowers = text(app, containing: "Your garden: 1 flower")
        XCTAssertTrue(flowers.waitForExistence(timeout: 5))
        app.terminate()

        // As if she'd just updated: the widget hasn't been mentioned yet.
        app.launchArguments = ["-widgetTutorial.offered", "NO"]
        app.launch()
        let start = app.staticTexts["tap to continue"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        for _ in 0..<8 where !orb.exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
            sleep(1)
        }
        let next = app.buttons["Next"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 8), "The widget was never mentioned")
        sleep(1)
        let tutorial = XCTAttachment(screenshot: app.screenshot())
        tutorial.lifetime = .keepAlways
        self.add(tutorial)
        // Step by step: it only ends on the last one.
        let gotIt = app.buttons["Got it"].firstMatch
        for _ in 0..<3 {
            XCTAssertFalse(gotIt.exists)
            next.tap()
            sleep(1)
        }
        XCTAssertTrue(gotIt.waitForExistence(timeout: 3))
        let last = XCTAttachment(screenshot: app.screenshot())
        last.lifetime = .keepAlways
        self.add(last)
        gotIt.tap()
        XCTAssertTrue(gotIt.waitForNonExistence(timeout: 5))
        XCTAssertFalse(flowers.exists, "Flowers behind the orb")
        sleep(1)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        self.add(shot)

        orb.tap()
        XCTAssertTrue(app.buttons["Buzzing"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(flowers.exists)
        // Sharing what's grown so far doesn't end the check-in.
        app.buttons["Share"].firstMatch.tap()
        let close = app.buttons["Close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        sleep(2)
        XCTAssertTrue(app.buttons["Buzzing"].firstMatch.exists)
    }

    /// Shown how, came back, still no widget: the sad cloud, only once.
    func testTheCloudIsSadWithoutAWidget() {
        let app = launch("luteal", "-offerWidget")
        let next = app.buttons["Next"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 15))
        sleep(1)
        for _ in 0..<3 { next.tap(); sleep(1) }
        app.buttons["Got it"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Got it"].firstMatch.waitForNonExistence(timeout: 5))

        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        let how = app.buttons["Show me how"].firstMatch
        XCTAssertTrue(how.waitForExistence(timeout: 8))
        sleep(1)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        self.add(shot)
        how.tap()
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        for _ in 0..<3 { next.tap(); sleep(1) }
        app.buttons["Got it"].firstMatch.tap()

        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        XCTAssertFalse(how.waitForExistence(timeout: 5))
    }

    /// After the check-in: the ring and any empty space open the cycle page.
    func testTappingTheCloudOrAroundItOpensCycle() {
        let app = XCUIApplication()
        app.launchArguments = ["-finishedGarden"]
        app.launch()
        let cloud = app.buttons["home-cycle"].firstMatch
        XCTAssertTrue(cloud.waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["My period started"].exists)
        sleep(2)
        // The cloud, below the ring, then beside it.
        for spot in [CGVector(dx: 0.5, dy: 0.42), CGVector(dx: 0.5, dy: 0.78), CGVector(dx: 0.05, dy: 0.45)] {
            app.coordinate(withNormalizedOffset: spot).tap()
            let page = app.staticTexts["your cycle"].firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: 5))
            app.buttons["Close"].firstMatch.tap()
            XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        }
    }

    /// Says what's missing first; with four logged cycles, real patterns.
    func testPatternsNeedCyclesThenShowHowOften() {
        let app = launch("luteal", "-open", "tracker")
        let learning = text(app, containing: "Still getting to know you")
        XCTAssertTrue(learning.waitForExistence(timeout: 15))

        app.launchArguments = ["-details", "-sampleHistory"]
        app.launch()
        XCTAssertTrue(app.staticTexts["your cycle so far"].waitForExistence(timeout: 15))
        app.launchArguments = ["-open", "tracker"]
        app.launch()
        XCTAssertTrue(text(app, containing: "4 of 4 cycles").waitForExistence(timeout: 15))
        XCTAssertFalse(learning.exists)
        let details = app.buttons["Full details"].firstMatch
        for _ in 0..<5 where !details.isHittable { app.swipeUp(velocity: .slow) }
        details.tap()
        XCTAssertTrue(app.staticTexts["your cycle so far"].waitForExistence(timeout: 5))
    }

    func testALatePeriodSaysWhyAndCanBeAdded() {
        let app = launch("late", "-open", "tracker")
        let why = app.buttons["Why might it be late?"].firstMatch
        XCTAssertTrue(why.waitForExistence(timeout: 15))
        sleep(2) // The first tap after a cold launch can be dropped.
        why.tap()
        XCTAssertTrue(text(app, containing: "Your recent cycles differed by up to 2 days").waitForExistence(timeout: 5))
        XCTAssertTrue(text(app, containing: "Stress").exists)
        let add = app.buttons["It came, add the day"].firstMatch
        for _ in 0..<3 where !add.isHittable { app.swipeUp() }
        add.tap()
        XCTAssertTrue(app.buttons["Save"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(text(app, containing: "Menstrual, day 1, Logged").waitForExistence(timeout: 5))
        XCTAssertFalse(why.exists)
    }

    /// Nothing until she logs; then an idea with its reason, hidden and back.
    func testSuggestionsFollowWhatSheLogs() {
        let app = launch("luteal", "-open", "tracker")
        XCTAssertTrue(text(app, containing: "Log how you feel for ideas").waitForExistence(timeout: 15))
        let drag = { (from: Double, to: Double) in
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: from)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: to)))
        }
        drag(0.8, 0.25)
        app.buttons["Log today"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Drained"].firstMatch.waitForExistence(timeout: 5))
        drag(0.8, 0.25)
        app.buttons["Cramps"].firstMatch.tap()
        XCTAssertFalse(app.buttons["Done"].exists)
        closeLog(app)
        let warmth = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Something warm' AND label CONTAINS 'You logged cramps'")).firstMatch
        XCTAssertTrue(warmth.waitForExistence(timeout: 5))
        warmth.tap()
        XCTAssertTrue(app.buttons["This helped"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Not for me"].firstMatch.tap()
        XCTAssertTrue(warmth.waitForNonExistence(timeout: 5))
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(warmth.waitForExistence(timeout: 5))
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

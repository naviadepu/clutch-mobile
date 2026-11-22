import XCTest

/// The demo video's walkthrough: a fresh install from the landing screen,
/// through onboarding and today's cards, to the bouquet, sharing, details,
/// free period products and past bouquets. Paced for a viewer, not for
/// speed. `scripts/record-demo.sh` records the Simulator between the
/// marker files this writes; run on its own, it's just a long UI test.
final class DemoWalkthrough: XCTestCase {
    private let markerDirectory = ProcessInfo.processInfo.environment["DEMO_MARKER_DIR"] ?? "/tmp/clutch-demo"

    override func setUp() {
        continueAfterFailure = true
    }

    func testDemoWalkthrough() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoHistory"]
        app.launch()
        mark("start")
        defer { mark("stop") }

        // Landing: the wordmark writes itself, then tap to continue.
        XCTAssertTrue(app.staticTexts["tap to continue"].waitForExistence(timeout: 15))
        pause(2)
        app.windows.firstMatch.tap()

        // Name: scribble it on the canvas.
        XCTAssertTrue(app.staticTexts["your name"].waitForExistence(timeout: 5))
        pause(1)
        scribbleName(in: app.windows.firstMatch)
        pause(1.5)
        app.buttons["Next"].tap()

        // Age: one tap moves on.
        XCTAssertTrue(app.staticTexts["How old are you?"].waitForExistence(timeout: 5))
        pause(2)
        app.buttons["18 – 24"].tap()

        // Another tracker app? New to this.
        XCTAssertTrue(app.staticTexts["Do you track your period with another app?"].waitForExistence(timeout: 5))
        pause(2)
        app.buttons["No, I'm new to this"].tap()

        // Last period: tap the day the sample history's last period began.
        XCTAssertTrue(app.staticTexts["When did your last period start?"].waitForExistence(timeout: 5))
        pause(2)
        pickLastPeriodDay(in: app, daysAgo: 25)

        // Cycle length.
        XCTAssertTrue(app.staticTexts["How long is your cycle?"].waitForExistence(timeout: 5))
        pause(2)
        app.buttons["26 to 32 days"].tap()

        // Payoff: her cycle wheel.
        XCTAssertTrue(app.staticTexts["You're all set"].waitForExistence(timeout: 5))
        pause(3)
        app.buttons["Start my garden"].tap()

        // The cloud's tour of the home screen: a tap anywhere moves on.
        let skip = app.buttons["Skip"]
        if skip.waitForExistence(timeout: 6) {
            for _ in 0..<6 where skip.exists {
                pause(2.2)
                app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
            }
            pause(1)
        }

        // Garden: start today's cards.
        let start = app.buttons["Start today"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        pause(2)
        start.tap()
        pause(1.5)
        answerDeck(in: app)

        // Bloom, flower lands, streak ticks up, then the share card opens.
        let cycleSoFar = app.buttons["your cycle so far"]
        XCTAssertTrue(cycleSoFar.waitForExistence(timeout: 20))
        pause(4)

        // Details: next period, today, what Clutch learned, doctor summary.
        cycleSoFar.tap()
        if app.staticTexts["your details"].waitForExistence(timeout: 5) {
            pause(3)
            for _ in 0..<4 {
                slowScroll(app, up: true)
                pause(2.2)
            }
            app.buttons["Back"].tap()
            pause(2)
        }

        // Free period products near her.
        let request = app.buttons["Free pads"]
        if request.waitForExistence(timeout: 5) {
            request.tap()
            allowLocation()
            pause(3)
            slowScroll(app, up: true)
            pause(2.5)
            app.swipeDown(velocity: .fast)
            pause(1.5)
        }

        // Every past bouquet, one per day she checked in.
        let bouquets = app.buttons["Bouquets"]
        if bouquets.waitForExistence(timeout: 5) {
            bouquets.tap()
            pause(2.5)
            slowScroll(app, up: true)
            pause(2)
            app.buttons["Close"].firstMatch.tap()
            pause(1.5)
        }
    }

    // MARK: - Steps

    /// Mood, energy, symptoms, flow: whichever cards today's deck holds.
    private func answerDeck(in app: XCUIApplication) {
        for _ in 0..<6 {
            pause(1)
            if app.buttons["your cycle so far"].exists { return }
            if app.staticTexts["How's your mood today?"].exists {
                pause(1.5); tapFront(app, "Okay")
            } else if app.staticTexts["How's your energy today?"].exists {
                pause(1.5); tapFront(app, "Low")
            } else if app.staticTexts["Anything else today?"].exists {
                // This card reports its buttons' frames offset from where
                // they're drawn, so tap where they are on screen.
                pause(1.5)
                let window = app.windows.firstMatch
                func tapAt(_ x: CGFloat, _ y: CGFloat) {
                    window.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
                }
                tapAt(0.78, 0.27); pause(0.6)   // cramps
                tapAt(0.51, 0.303); pause(0.6)  // bloating
                tapAt(0.51, 0.336); pause(1)    // cravings
                tapAt(0.50, 0.412)              // Done
            } else if app.staticTexts["How's your flow today?"].exists {
                pause(1.5); tapFront(app, "Light flow")
            } else if app.staticTexts["Yesterday was rough. What helped?"].exists {
                // Same offset frames as the symptoms card.
                pause(1.5)
                let window = app.windows.firstMatch
                func tapAt(_ x: CGFloat, _ y: CGFloat) {
                    window.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
                }
                tapAt(0.80, 0.297); pause(0.6)  // heating pad
                tapAt(0.51, 0.333); pause(1)    // rest
                tapAt(0.50, 0.412)              // Done
            } else {
                return
            }
        }
    }

    /// The cards behind the top one are still in the tree with the same
    /// labels, a little lower down, so tap the highest enabled match. The
    /// card's surface reports buttons as not hittable, so tap the spot.
    private func tapFront(_ app: XCUIApplication, _ label: String) {
        let matches = app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).allElementsBoundByIndex
            .filter(\.isEnabled)
        matches.min { $0.frame.minY < $1.frame.minY }?
            .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    /// "Navi" in straight strokes on the PencilKit canvas.
    private func scribbleName(in window: XCUIElement) {
        let origin = window.coordinate(withNormalizedOffset: CGVector(dx: 0.24, dy: 0.46))
        let w = window.frame.width * 0.12
        let h = window.frame.width * 0.16
        func stroke(_ points: [(CGFloat, CGFloat)]) {
            for (a, b) in zip(points, points.dropFirst()) {
                origin.withOffset(CGVector(dx: a.0 * w, dy: a.1 * h))
                    .press(forDuration: 0.02, thenDragTo: origin.withOffset(CGVector(dx: b.0 * w, dy: b.1 * h)), withVelocity: 600, thenHoldForDuration: 0)
            }
        }
        stroke([(0, 1), (0, 0), (0.8, 1), (0.8, 0)])                  // N
        stroke([(1.9, 0.45), (1.3, 0.5), (1.2, 0.9), (1.6, 1), (1.9, 0.75)])
        stroke([(1.9, 0.4), (1.9, 1)])                                   // a
        stroke([(2.3, 0.4), (2.65, 1), (3.0, 0.4)])                      // v
        stroke([(3.4, 0.45), (3.4, 1)])                                  // i
        stroke([(3.4, 0.18), (3.43, 0.22)])
    }

    /// Taps the day `daysAgo` before today in the five-week grid.
    private func pickLastPeriodDay(in app: XCUIApplication, daysAgo: Int) {
        let day = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now)!
        let label = day.formatted(date: .complete, time: .omitted)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch.tap()
    }

    /// The system location prompt the Request screen asks for.
    private func allowLocation() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow While Using App"]
        if allow.waitForExistence(timeout: 4) {
            pause(1.5)
            allow.tap()
        }
    }

    private func slowScroll(_ app: XCUIApplication, up: Bool) {
        let window = app.windows.firstMatch
        let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.75 : 0.3))
        let to = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.3 : 0.75))
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: 450, thenHoldForDuration: 0.2)
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func mark(_ name: String) {
        try? FileManager.default.createDirectory(atPath: markerDirectory, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: "\(markerDirectory)/\(name)", contents: nil)
    }
}

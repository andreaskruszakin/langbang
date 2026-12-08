import XCTest

/// Drives the whole app at a watchable pace while the simulator records, for hand-backs and demos.
/// It is a script, not a test: it skips unless LANGBANG_RECORD=1 is set for the test runner
/// (`TEST_RUNNER_LANGBANG_RECORD=1 xcodebuild test ... -only-testing:LangBangUITests/WalkthroughRecording`).
/// `scripts/langbang-walkthrough.sh` records it.
final class WalkthroughRecording: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LANGBANG_RECORD"] == "1", "Recording script; set LANGBANG_RECORD=1")
        continueAfterFailure = false
    }

    func testWalkthrough() {
        app.launchArguments = ["-reset"]
        app.launch()

        // Welcome: two speakers go by while the chips turn over.
        XCTAssertTrue(app.buttons["get-started"].waitForExistence(timeout: 5))
        hold(7)
        app.buttons["get-started"].tap()

        // Language, level, why, topics, daily goal, the plan, the reminder offer.
        hold(1.6)
        app.buttons["continue"].tap()
        hold(1)
        app.buttons["level-new"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        hold(1)
        app.buttons["reason-curious"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        hold(1)
        app.buttons["topic-food"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        hold(3)
        app.buttons["commit"].tap()
        hold(2)
        app.buttons["skip-reminder"].tap()

        // The first tap.
        XCTAssertTrue(app.buttons["try-word"].waitForExistence(timeout: 3))
        hold(1.5)
        app.buttons["try-word"].tap()
        hold(2.5)
        app.buttons["start"].tap()

        // The feed: listen, tap the new word, save it.
        let word = app.buttons["token-oishii"]
        XCTAssertTrue(word.waitForExistence(timeout: 5))
        hold(4)
        word.tap()
        XCTAssertTrue(app.staticTexts["meaning-here"].waitForExistence(timeout: 3))
        hold(3)
        app.buttons["save-word"].tap()
        XCTAssertTrue(app.staticTexts["meaning-here"].waitForNonExistence(timeout: 3))
        hold(2)

        // Three more clips, then the saved word comes back and passes: caught.
        let feed = app.scrollViews.firstMatch
        for expected in ["token-asagohan", "token-mise", "token-ichiban"] {
            feed.swipeUp()
            XCTAssertTrue(app.buttons[expected].firstMatch.waitForExistence(timeout: 4))
            hold(3)
        }
        feed.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["caught-toast"].firstMatch.waitForExistence(timeout: 3))
        hold(3)

        // The rail: slow it down, change the subtitles.
        onScreen("rail-slow").tap()
        hold(2.5)
        onScreen("rail-subs").tap()
        hold(2)
        onScreen("rail-subs").tap()
        hold(2)

        // Saved, one word's card, and where the clips come from.
        app.tabBars.buttons["Saved"].tap()
        hold(2.5)
        app.buttons["saved-oishii"].tap()
        hold(3)
        app.swipeDown(velocity: .fast)
        hold(1.5)
        app.buttons["Sources"].firstMatch.tap()
        hold(2)
        app.swipeUp()
        hold(2.5)
    }

    /// The rail exists once per page in the feed; this is the copy on the page in view.
    private func onScreen(_ identifier: String) -> XCUIElement {
        let matches = app.buttons.matching(identifier: identifier).allElementsBoundByIndex
        return matches.first { $0.isHittable } ?? matches[0]
    }

    /// Lets the viewer look. A recording needs pacing that a test never would.
    private func hold(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "hold")], timeout: seconds)
    }
}

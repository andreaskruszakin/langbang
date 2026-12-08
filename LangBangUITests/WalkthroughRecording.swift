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
        app.buttons["topic-anime"].tap()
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

        // The feed: listen to one, then on the next tap 僕 and save it.
        let feed = app.scrollViews.firstMatch
        XCTAssertTrue(app.buttons["token-hontouni"].firstMatch.waitForExistence(timeout: 5))
        hold(5)
        feed.swipeUp()
        XCTAssertTrue(app.buttons["token-boku"].firstMatch.waitForExistence(timeout: 4))
        hold(3)
        onScreen("token-boku").tap()
        XCTAssertTrue(app.staticTexts["meaning-here"].waitForExistence(timeout: 3))
        hold(3)
        app.buttons["save-word"].tap()
        XCTAssertTrue(app.staticTexts["meaning-here"].waitForNonExistence(timeout: 3))
        hold(2)

        // A few clips on, 僕 comes back (the return rule pulls its clip forward), then passes: caught.
        let seenBefore = app.descendants(matching: .any).matching(identifier: "seen-before")
        func returned() -> Bool { seenBefore.allElementsBoundByIndex.contains { $0.isHittable } }
        var swipes = 0
        while !returned(), swipes < 6 {
            feed.swipeUp()
            hold(3)
            swipes += 1
        }
        XCTAssertTrue(returned(), "僕 never came back")
        hold(2)
        feed.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["sticker-firstCatch"].firstMatch.waitForExistence(timeout: 6))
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
        app.buttons["saved-boku"].tap()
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

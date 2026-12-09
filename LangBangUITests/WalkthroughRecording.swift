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

        // Hello: the word pills drift behind the headline.
        XCTAssertTrue(app.buttons["get-started"].waitForExistence(timeout: 5))
        hold(4)
        app.buttons["get-started"].tap()

        // Language, level, Check (one word right, then a miss), why, good news, topics, daily,
        // building, the curve, reviews, the reminder offer, and Ready's card turning over.
        hold(1.6)
        app.buttons["continue"].tap()
        hold(1)
        app.buttons["level-fewWords"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        XCTAssertTrue(app.staticTexts["placement-question"].waitForExistence(timeout: 3))
        hold(2)
        app.buttons["eat"].tap()
        hold(2)
        app.buttons["placement-answer-0"].tap()
        // A right answer asks the next word, so skip from there; a miss ends the test by itself.
        if !app.buttons["reason-anime"].waitForExistence(timeout: 2.5) { app.buttons["skip-placement"].tap() }
        XCTAssertTrue(app.buttons["reason-anime"].waitForExistence(timeout: 8))
        hold(1)
        app.buttons["reason-anime"].tap()
        hold(0.6)
        app.buttons["reason-people"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        hold(3)
        app.buttons["continue"].tap()
        hold(1.5)
        app.buttons["continue"].tap()
        hold(1)
        app.buttons["goal-3"].tap()
        hold(1.2)
        app.buttons["continue"].tap()
        XCTAssertTrue(app.buttons["commit"].waitForExistence(timeout: 6))
        hold(3)
        app.buttons["commit"].tap()
        hold(3)
        app.buttons["continue"].tap()
        hold(2.5)
        app.buttons["skip-reminder"].tap()
        hold(2)
        app.buttons["start"].tap()

        // One full round, hands-free: the new-word cards run on their countdown, the clips play on
        // by themselves, then five tests and the round end.
        XCTAssertTrue(app.descendants(matching: .any)["new-word-card"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["test-page"].firstMatch.waitForExistence(timeout: 180))
        let roundEnd = app.descendants(matching: .any)["round-end"].firstMatch
        var answered = 0
        while !roundEnd.exists, answered < 5 {
            let answer = app.buttons["answer-\(answered % 4)"]
            XCTAssertTrue(answer.waitForExistence(timeout: 20))
            hold(2)
            answer.tap()
            answered += 1
            hold(2.2)
        }
        XCTAssertTrue(roundEnd.waitForExistence(timeout: 5))
        hold(3)
        app.buttons["next-word"].tap()
        hold(3)

        // A word in the dictionary, then the More sheet.
        let play = app.buttons["play-clip"]
        while play.waitForExistence(timeout: 2) { play.tap() }
        hold(2)
        let tokens = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'token-'")).allElementsBoundByIndex
        (tokens.first { $0.isHittable } ?? tokens[0]).tap()
        hold(3)
        app.buttons["Kanji"].tap()
        hold(2)
        app.buttons["Grammar"].tap()
        hold(2)
        app.swipeDown(velocity: .fast)
        hold(1.5)
        onScreen("more").tap()
        hold(2.5)
        app.swipeDown(velocity: .fast)
        hold(1)

        // Your words, one word's entry, Settings and where the clips come from.
        app.buttons["words-seen"].tap()
        hold(2.5)
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'word-'")).firstMatch.tap()
        hold(3)
        app.swipeDown(velocity: .fast)
        hold(1.5)
        app.buttons["open-settings"].tap()
        hold(1.5)
        app.buttons["settings-sources"].tap()
        hold(2)
        app.swipeUp()
        hold(2.5)
    }

    /// The bottom row exists once per page in the feed; this is the copy on the page in view.
    private func onScreen(_ identifier: String) -> XCUIElement {
        let matches = app.buttons.matching(identifier: identifier).allElementsBoundByIndex
        return matches.first { $0.isHittable } ?? matches[0]
    }

    /// Lets the viewer look. A recording needs pacing that a test never would.
    private func hold(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "hold")], timeout: seconds)
    }
}

import XCTest

/// Calls the real ElevenLabs agent from the Talk tab and checks Bang answers out loud.
/// Needs the network and a microphone, so it skips unless LANGBANG_LIVE=1 is set for the runner
/// (`TEST_RUNNER_LANGBANG_LIVE=1 xcodebuild test ... -only-testing:LangBangUITests/TalkLive`).
final class TalkLive: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LANGBANG_LIVE"] == "1", "Live call; set LANGBANG_LIVE=1")
        continueAfterFailure = false
    }

    func testBangAnswers() {
        app.launchArguments = ["-reset", "-topics", "food", "-seedWords", "-talk"]
        app.launch()

        let button = app.buttons["talk-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        pause(2)
        call(button, hold: 8)
    }

    /// The second call in one session is the one that used to fail: the audio engine was set up
    /// again on top of the first call's.
    func testBangAnswersASecondCall() {
        app.launchArguments = ["-reset", "-topics", "food", "-seedWords", "-talk"]
        app.launch()

        let button = app.buttons["talk-button"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        pause(2)
        call(button, hold: 3)
        call(button, hold: 3)
        XCTAssertEqual(app.state, .runningForeground, "The app quit on the second call")
    }

    /// One call: Start talking, Bang answers out loud, End, and the screen is back where it began.
    private func call(_ button: XCUIElement, hold: TimeInterval) {
        button.tap()
        let speaking = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'talk-status' AND label == 'Bang is talking'")).firstMatch
        XCTAssertTrue(speaking.waitForExistence(timeout: 15), "Bang never started talking")
        pause(hold)
        XCTAssertEqual(button.label, "End")
        button.tap()
        XCTAssertTrue(app.staticTexts["Say it out loud"].waitForExistence(timeout: 3))
        pause(1)
    }

    private func pause(_ seconds: TimeInterval) {
        let wait = XCTestExpectation(description: "pause")
        _ = XCTWaiter.wait(for: [wait], timeout: seconds)
    }
}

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
        button.tap()

        let speaking = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'talk-status' AND label == 'Bang is talking'")).firstMatch
        XCTAssertTrue(speaking.waitForExistence(timeout: 15), "Bang never started talking")
        pause(8)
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

import XCTest

/// Talk without a call: the demo plays a short call (`-talkBang speaking`), so the transcript can be
/// checked on any Mac. `TalkLive` makes a real call.
final class TalkUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// During a call both sides read back as text, and a long line from Bang wraps whole instead of
    /// stopping at an ellipsis.
    func testTheCallReadsBackWholeLinesFromBothSides() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-talk", "-talkBang", "speaking"]
        app.launch()
        let you = app.staticTexts["talk-you"]
        XCTAssertTrue(you.waitForExistence(timeout: 5), "What the learner said isn't on screen")
        XCTAssertTrue(you.label.hasPrefix("You: "), you.label)
        let bang = app.staticTexts["talk-bubble"]
        XCTAssertTrue(bang.exists)
        XCTAssertTrue(bang.label.hasSuffix("tonkotsu?"), bang.label)
        // Four lines of text at 19pt with 4pt between them, plus the bubble's padding.
        XCTAssertGreaterThan(bang.frame.height, 90, "Bang's long line didn't wrap")
        XCTAssertLessThanOrEqual(bang.frame.maxX, app.windows.firstMatch.frame.maxX)
    }
}

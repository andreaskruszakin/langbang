import XCTest

/// Walks the core loop with real taps and swipes: pick a topic, tap the new word, save it,
/// watch it come back two clips later, let it pass, and find it caught in Saved.
final class CoreLoopUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testOnboardingLeadsToFeed() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted"]
        app.launch()
        app.buttons["get-started"].tap()
        // Only live languages can be picked.
        XCTAssertFalse(app.buttons["language-ko"].isEnabled)
        app.buttons["continue"].tap()
        XCTAssertFalse(app.buttons["continue"].isEnabled)
        app.buttons["level-new"].tap()
        app.buttons["continue"].tap()
        // "Just because" picks no topics, so the topic step starts empty.
        XCTAssertFalse(app.buttons["continue"].isEnabled)
        app.buttons["reason-curious"].tap()
        app.buttons["continue"].tap()
        XCTAssertFalse(app.buttons["continue"].isEnabled)
        app.buttons["topic-food"].tap()
        app.buttons["continue"].tap()
        app.buttons["continue"].tap()
        app.buttons["commit"].tap()
        app.buttons["skip-reminder"].tap()
        app.buttons["try-word"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["try-card"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["start"].tap()
        XCTAssertTrue(app.buttons["token-oishii"].waitForExistence(timeout: 5))
        // "Brand new" turns the English line on.
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForExistence(timeout: 3))
    }

    func testSaveReturnAndCatch() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food"]
        app.launch()

        // Tap the new word: the card opens with the meaning in this sentence.
        let word = app.buttons["token-oishii"]
        XCTAssertTrue(word.waitForExistence(timeout: 5))
        word.tap()
        XCTAssertTrue(app.staticTexts["meaning-here"].waitForExistence(timeout: 3))
        app.buttons["save-word"].tap()
        XCTAssertTrue(app.staticTexts["meaning-here"].waitForNonExistence(timeout: 3))

        // The saved word comes back two clips later: food-5 is pulled up to follow food-2 and food-3.
        let feed = app.scrollViews.firstMatch
        for expected in ["token-asagohan", "token-mise", "token-ichiban"] {
            feed.swipeUp()
            XCTAssertTrue(app.buttons[expected].firstMatch.waitForExistence(timeout: 4), "expected \(expected)")
        }
        XCTAssertTrue(app.descendants(matching: .any)["seen-before"].firstMatch.waitForExistence(timeout: 4))

        // Let it pass without a tap: caught.
        feed.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["caught-toast"].firstMatch.waitForExistence(timeout: 3))
        app.tabBars.buttons["Saved"].tap()
        let row = app.buttons["saved-oishii"]
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertTrue(row.label.contains("Caught"), row.label)
    }

    func testSubtitleModesCycle() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "tokyo"]
        app.launch()
        let subs = app.buttons["rail-subs"].firstMatch
        XCTAssertTrue(subs.waitForExistence(timeout: 5))
        subs.tap()
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForExistence(timeout: 2))
        subs.tap()
        XCTAssertTrue(app.staticTexts["Ears only. Brave."].firstMatch.waitForExistence(timeout: 2))
    }
}

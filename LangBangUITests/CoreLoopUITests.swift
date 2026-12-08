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

    func testSaveReturnAndCatch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "anime"]
        app.launch()

        // 僕 (boku) is said in the second anime clip and again in the last one. Save it there.
        let feed = app.scrollViews.firstMatch
        XCTAssertTrue(app.buttons["token-hontouni"].firstMatch.waitForExistence(timeout: 5))
        feed.swipeUp()
        XCTAssertTrue(app.buttons["token-boku"].firstMatch.waitForExistence(timeout: 4))
        // The next clip is prepared off screen and can say the same word, so tap the one on screen.
        let screen = app.windows.firstMatch.frame
        let visible = app.buttons.matching(identifier: "token-boku").allElementsBoundByIndex
            .map(\.frame).first { screen.contains(CGPoint(x: $0.midX, y: $0.midY)) }
        let frame = try XCTUnwrap(visible, "no on-screen boku")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
        XCTAssertTrue(app.staticTexts["meaning-here"].waitForExistence(timeout: 3))
        app.buttons["save-word"].tap()
        XCTAssertTrue(app.staticTexts["meaning-here"].waitForNonExistence(timeout: 3))
        // Two clips seen. Opening and closing a card must not count the clip again.
        let ring = app.descendants(matching: .any)["today-ring"].firstMatch
        XCTAssertTrue(ring.label.hasPrefix("2 of "), ring.label)

        // The saved word comes back within a few clips, marked as seen before.
        // The clip after the current one is already built off screen, so only an on-screen marker counts.
        let seenBefore = app.descendants(matching: .any).matching(identifier: "seen-before")
        func onScreen() -> Bool { seenBefore.allElementsBoundByIndex.contains { $0.isHittable } }
        var swipes = 0
        while !onScreen(), swipes < 6 {
            feed.swipeUp()
            _ = seenBefore.firstMatch.waitForExistence(timeout: 2)
            swipes += 1
        }
        XCTAssertTrue(onScreen(), "the saved word never came back")

        // Let it pass without a tap: caught, and the first catch lands its sticker.
        feed.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["sticker-firstCatch"].firstMatch.waitForExistence(timeout: 3))
        app.tabBars.buttons["Saved"].tap()
        let row = app.buttons["saved-boku"]
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertTrue(row.label.contains("Caught"), row.label)
    }

    func testSubtitleModesCycle() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food"]
        app.launch()
        let subs = app.buttons["rail-subs"].firstMatch
        XCTAssertTrue(subs.waitForExistence(timeout: 5))
        // English is on by default, with a short label under each word.
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForExistence(timeout: 2))
        subs.tap()
        XCTAssertTrue(app.staticTexts["Ears only. Brave."].firstMatch.waitForExistence(timeout: 2))
        subs.tap()
        XCTAssertTrue(app.staticTexts["english-line"].firstMatch.waitForNonExistence(timeout: 2))
    }
}

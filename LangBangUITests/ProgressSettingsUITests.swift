import XCTest

/// The first day counting against the goal picked in onboarding, and Settings that survive a
/// relaunch.
final class ProgressSettingsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testStreakOpensProgressAndReturnsToTheSameClip() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-freezeAt", "0.48",
                               "-seedDays", "4", "-seedWords", "-seedAwards"]
        app.launch()
        let flame = app.buttons["streak-progress"]
        XCTAssertTrue(flame.waitForExistence(timeout: 6))
        let banner = app.descendants(matching: .any)["day-banner"].firstMatch
        XCTAssertTrue(banner.waitForNonExistence(timeout: 8))
        XCTAssertEqual(flame.value as? String, "5 days in a row")
        XCTAssertGreaterThanOrEqual(flame.frame.width, 44)
        XCTAssertGreaterThanOrEqual(flame.frame.height, 44)
        let words = app.buttons["words-seen"]
        XCTAssertGreaterThanOrEqual(flame.frame.minX, words.frame.maxX)
        XCTAssertEqual(flame.frame.midY, words.frame.midY, accuracy: 2)
        let playhead = app.descendants(matching: .any)["clip-progress"].firstMatch
        let position = playhead.value as? String
        XCTAssertNotNil(position)
        flame.tap()
        let all = app.descendants(matching: .any)
        let card = all["streak-card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 4))
        XCTAssertTrue(card.label.contains("5 days in a row"), card.label)
        let level = all["progress-level"].firstMatch
        XCTAssertTrue(level.label.contains("360 EXP to level 4"), level.label)
        XCTAssertTrue(all["shelf-threeDays"].firstMatch.label.contains(", earned "))
        let recalled = all["stat-recalled"].firstMatch
        XCTAssertTrue(recalled.label.contains("5"), recalled.label)
        app.buttons["progress-cards"].tap()
        XCTAssertTrue(app.staticTexts["words-count"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(card.waitForExistence(timeout: 4))
        card.tap()
        let calendar = all["days-sheet"].firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout: 4))
        let handle = calendar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.01))
        handle.press(forDuration: 0.1, thenDragTo: calendar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)))
        XCTAssertTrue(calendar.waitForNonExistence(timeout: 4))
        app.buttons["close-progress"].tap()
        XCTAssertTrue(card.waitForNonExistence(timeout: 4))
        XCTAssertTrue(flame.waitForExistence(timeout: 4))
        XCTAssertEqual(playhead.value as? String, position)
        XCTAssertTrue(app.buttons["level-pill"].label.hasSuffix(", 640 EXP"))
        XCTAssertEqual(flame.value as? String, "5 days in a row")
    }

    func testResetReturnsToWelcome() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-seedWords", "-jump", "clip", "-manual"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-settings"].waitForExistence(timeout: 6))
        app.buttons["tab-settings"].tap()
        XCTAssertTrue(app.buttons["settings-reset"].waitForExistence(timeout: 5))
        app.swipeUp()
        app.buttons["settings-reset"].tap()
        let reset = app.alerts.buttons["Reset"]
        XCTAssertTrue(reset.waitForExistence(timeout: 3))
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Reset"
        shot.lifetime = .keepAlways
        add(shot)
        reset.tap()
        let start = app.buttons["get-started"]
        let welcomed = start.waitForExistence(timeout: 5)
        let result = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        result.name = "Welcome"
        result.lifetime = .keepAlways
        add(result)
        XCTAssertTrue(welcomed, "Reset must start at the first onboarding screen")
        start.tap()
        XCTAssertTrue(app.buttons["language-ja"].waitForExistence(timeout: 5))
        app.buttons["continue"].tap()
        XCTAssertTrue(app.buttons["level-justMet"].waitForExistence(timeout: 5))
    }

    /// Onboarding to the feed with a goal of one round: travel picks food and Tokyo life, the feed
    /// opening makes day one, and Progress shows the goal in rounds.
    func testOnboardingGoalCountsInRoundsAndDayOneCounts() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted"]
        app.launch()
        app.walkOnboarding(level: "level-fewWords", reason: "reason-travel", topics: ["food", "tokyo"], goal: "goal-1")

        // Past the new-word cards, the opening clip plays.
        let play = app.buttons["play-clip"]
        while play.waitForExistence(timeout: 2) { play.tap() }
        XCTAssertTrue(app.descendants(matching: .any)["active-clip"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["level-pill"].tap()
        let streak = app.descendants(matching: .any)["streak-card"].firstMatch
        XCTAssertTrue(streak.waitForExistence(timeout: 3))
        XCTAssertTrue(streak.label.contains("Day one"), streak.label)
        // A clip watched makes the day, and the goal still waits on a whole round.
        XCTAssertTrue(streak.label.contains("Today's goal is 1 round"), streak.label)
    }

    /// Change the daily goal and the subtitle default, relaunch, and both are still set.
    func testSettingsPersistAfterRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-settings"]
        app.launch()
        // Opening on Settings plays no clip to the end, so today hasn't counted.
        let progress = app.buttons["settings-progress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        progress.tap()
        let streak = app.descendants(matching: .any)["streak-card"].firstMatch
        XCTAssertTrue(streak.waitForExistence(timeout: 3))
        XCTAssertTrue(streak.label.contains("No days yet"), streak.label)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let goal = app.buttons["settings-goal"]
        XCTAssertTrue(goal.waitForExistence(timeout: 3))
        goal.tap()
        app.buttons["goal-6"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(goal.waitForExistence(timeout: 3))
        XCTAssertTrue(goal.label.contains("6 rounds"), goal.label)
        app.buttons["settings-subtitles-Off"].tap()
        XCTAssertTrue(app.buttons["settings-subtitles-Off"].isSelected)

        app.terminate()
        app.launchArguments = ["-muted", "-settings"]
        app.launch()
        XCTAssertTrue(app.buttons["settings-goal"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["settings-goal"].label.contains("6 rounds"), app.buttons["settings-goal"].label)
        XCTAssertTrue(app.buttons["settings-subtitles-Off"].isSelected)
    }

    /// A sticker lands over the feed and goes on the shelf; the rest of the shelf stays locked.
    /// Past the cards, because a sticker waits for a card to finish.
    func testStickerLandsAndGoesOnTheShelf() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-jump", "clip", "-sticker", "threeDays"]
        app.launch()
        let sticker = app.descendants(matching: .any)["sticker-threeDays"].firstMatch
        XCTAssertTrue(sticker.waitForExistence(timeout: 8))
        XCTAssertTrue(sticker.label.contains("Not a quitter"), sticker.label)
        app.buttons["level-pill"].tap()
        let earned = app.descendants(matching: .any)["shelf-threeDays"].firstMatch
        XCTAssertTrue(earned.waitForExistence(timeout: 3))
        XCTAssertTrue(earned.label.contains("earned"), earned.label)
        let locked = app.descendants(matching: .any)["shelf-sevenDays"].firstMatch
        XCTAssertTrue(locked.label.contains("not earned yet"), locked.label)
    }

    /// A sticker earned while the first new-word card is up waits for the card, then lands on the clip.
    func testStickerWaitsForTheCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-sticker", "fiveInARow"]
        app.launch()
        let card = app.descendants(matching: .any)["new-word-card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "No new-word card")
        let sticker = app.descendants(matching: .any)["sticker-fiveInARow"].firstMatch
        // The sticker is earned 3.6 seconds in, while the card is still up.
        var waited = 0.0
        while card.exists, waited < 30 {
            XCTAssertFalse(sticker.exists, "The sticker landed on the card")
            Thread.sleep(forTimeInterval: 0.25)
            waited += 0.25
        }
        XCTAssertTrue(sticker.waitForExistence(timeout: 10), "The sticker never landed after the card")
    }
}

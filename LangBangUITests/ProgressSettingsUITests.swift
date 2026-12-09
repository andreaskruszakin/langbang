import XCTest

/// The first day counting against the goal picked in onboarding, and Settings that survive a
/// relaunch.
final class ProgressSettingsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Onboarding to the feed with a goal of one round: travel picks food and Tokyo life, the first
    /// clip that counts makes day one, and Progress shows the goal in rounds.
    func testOnboardingGoalCountsInRoundsAndDayOneCounts() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted"]
        app.launch()
        app.walkOnboarding(level: "level-fewWords", reason: "reason-travel", topics: ["food", "tokyo"], goal: "goal-1")

        // Past the new-word cards, the opening clip plays; it counts once 80% of it has played.
        let play = app.buttons["play-clip"]
        while play.waitForExistence(timeout: 2) { play.tap() }
        XCTAssertTrue(app.descendants(matching: .any)["day-banner"].firstMatch.waitForExistence(timeout: 20))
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
    func testStickerLandsAndGoesOnTheShelf() {
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-muted", "-topics", "food", "-sticker", "threeDays"]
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
}

import XCTest

/// Walks the first run (`TunnelVision/Presentation/Onboarding/FirstRun/`) from its first screen
/// to Today and checks that the habit made on the way is there. Every step keeps a screenshot
/// named `firstrun-<nn>-<slug>`.
///
/// The app runs with `-demoOnboarding`, so the network is cut and nothing reaches the backend.
final class FirstRunUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Change when the habit happens, take the reminder, land on Today, open the habit.
    @MainActor
    func testWritesOneHabitAndLandsOnToday() throws {
        launch()
        let cue = app.buttons["first-run-b-part-cue"]
        XCTAssertTrue(cue.waitForExistence(timeout: 20), "The sentence never appeared")
        keep("firstrun-01-sentence")

        cue.tap()
        let beforeBed = app.buttons["first-run-b-cue-before bed"]
        XCTAssertTrue(beforeBed.waitForExistence(timeout: 5))
        keep("firstrun-02-when-picker")
        beforeBed.tap()
        XCTAssertTrue(app.buttons["before bed"].waitForExistence(timeout: 5), "The sentence kept the old time")
        keep("firstrun-03-sentence-changed")

        app.buttons["first-run-b-make"].tap()
        let remind = app.buttons["first-run-b-remind"]
        XCTAssertTrue(remind.waitForExistence(timeout: 5))
        keep("firstrun-04-reminder")

        remind.tap()
        allowSystemAlert()
        assertTodayShows(["Read"])
        keep("firstrun-05-today", after: 1.5)

        // The habit made on the way works like a seeded one, and Today offers to keep it.
        app.buttons["Read"].firstMatch.tap()
        keep("firstrun-06-detail", after: 2)
        app.terminate()
    }

    /// Skip the reminder, then Today offers to save the habit behind an account.
    @MainActor
    func testNoReminderStillReachesTodayAndOffersToSave() throws {
        launch()
        let make = app.buttons["first-run-b-make"]
        XCTAssertTrue(make.waitForExistence(timeout: 20))
        make.tap()
        let skip = app.buttons["first-run-b-skip-reminder"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        skip.tap()
        assertTodayShows(["Read"])
        openSaveHabits()
        keep("firstrun-07-save-habits")
    }

    /// The largest accessibility text size: the sentence wraps and both steps stay usable.
    @MainActor
    func testAtAccessibilityTextSize() throws {
        launch(extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        let make = app.buttons["first-run-b-make"]
        XCTAssertTrue(make.waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["first-run-b-part-days"].isHittable, "The last part of the sentence is off screen")
        keep("firstrun-11-large-text-sentence")
        XCTAssertTrue(make.isHittable)
        make.tap()
        let skip = app.buttons["first-run-b-skip-reminder"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        keep("firstrun-12-large-text-reminder")
        XCTAssertTrue(skip.isHittable)
        skip.tap()
        assertTodayShows(["Read"])
        keep("firstrun-13-large-text-today", after: 1.5)
    }

    // MARK: - Helpers

    @MainActor
    private func launch(extra: [String] = []) {
        app.launchArguments = ["-demoOnboarding", "-firstRun"] + extra
        app.launch()
    }

    @MainActor
    private func assertTodayShows(_ titles: [String], file: StaticString = #filePath, line: UInt = #line) {
        for title in titles {
            let row = app.buttons["habit-action-\(title)"]
            XCTAssertTrue(row.waitForExistence(timeout: 20), "\(title) is not on Today", file: file, line: line)
        }
    }

    @MainActor
    private func openSaveHabits() {
        let save = app.buttons["today-save-habits"]
        for _ in 0..<4 where !save.isHittable { app.swipeUp() }
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Today does not offer to save the habits")
        save.tap()
        XCTAssertTrue(app.staticTexts["Create an account to keep your habits and streaks."].waitForExistence(timeout: 5))
    }

    /// The notification prompt belongs to the system.
    @MainActor
    private func allowSystemAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.alerts.buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 8) { allow.tap() }
    }

    @MainActor
    private func settle(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [expectation(description: "settle")], timeout: seconds)
    }

    @MainActor
    private func keep(_ name: String, after delay: TimeInterval = 0.6) {
        settle(delay)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

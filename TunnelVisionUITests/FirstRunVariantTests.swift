import XCTest

/// Walks each first-run variant (`TunnelVision/Presentation/Onboarding/FirstRun/`) from its
/// first screen to Today and checks that the habits made on the way are there and work. Every
/// step keeps a screenshot named `firstrun-<variant>-<nn>-<slug>` for the contact sheets.
///
/// The app runs with `-demoOnboarding`, so the network is cut and nothing reaches the backend.
final class FirstRunVariantTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// A: three chips from the wall, one time changed, then Today with all three.
    @MainActor
    func testVariantAPicksFromTheWall() throws {
        launch("A")
        let read = app.buttons["first-run-chip-Read"]
        XCTAssertTrue(read.waitForExistence(timeout: 20), "The wall never appeared")
        XCTAssertTrue(app.otherElements["first-run-switcher"].exists || app.buttons["first-run-switch-A"].exists)
        keep("firstrun-A-01-wall")

        read.tap()
        app.buttons["first-run-chip-Drink water"].tap()
        app.buttons["first-run-chip-Walk"].tap()
        let start = app.buttons["first-run-a-start"]
        XCTAssertEqual(start.label, "Start with these 3")
        keep("firstrun-A-02-three-picked")

        start.tap()
        let evening = app.buttons["first-run-time-Walk-Evening"]
        XCTAssertTrue(evening.waitForExistence(timeout: 5))
        evening.tap()
        XCTAssertTrue(evening.isSelected)
        keep("firstrun-A-03-times")

        app.buttons["first-run-a-finish"].tap()
        assertTodayShows(["Drink water", "Walk", "Read"])
        keep("firstrun-A-04-today", after: 1.5)

        // A habit made on the way takes progress like a seeded one.
        let water = app.buttons["habit-action-Drink water"]
        let before = water.value as? String
        water.tap()
        settle(1)
        XCTAssertNotEqual(water.value as? String, before, "Logging progress changed nothing")

        openSaveHabits()
        keep("firstrun-A-05-save-habits")
    }

    /// B: change when the habit happens, take the reminder, land on Today, open the habit.
    @MainActor
    func testVariantBWritesOneHabit() throws {
        launch("B")
        let cue = app.buttons["first-run-b-part-cue"]
        XCTAssertTrue(cue.waitForExistence(timeout: 20), "The sentence never appeared")
        keep("firstrun-B-01-sentence")

        cue.tap()
        let beforeBed = app.buttons["first-run-b-cue-before bed"]
        XCTAssertTrue(beforeBed.waitForExistence(timeout: 5))
        keep("firstrun-B-02-when-picker")
        beforeBed.tap()
        XCTAssertTrue(app.buttons["before bed"].waitForExistence(timeout: 5), "The sentence kept the old time")
        keep("firstrun-B-03-sentence-changed")

        app.buttons["first-run-b-make"].tap()
        let remind = app.buttons["first-run-b-remind"]
        XCTAssertTrue(remind.waitForExistence(timeout: 5))
        keep("firstrun-B-04-reminder")

        remind.tap()
        allowSystemAlert()
        assertTodayShows(["Read"])
        keep("firstrun-B-05-today", after: 1.5)

        app.buttons["Read"].firstMatch.tap()
        keep("firstrun-B-06-detail", after: 2)
    }

    /// C: two answers, the plan they make, then Today with that plan.
    @MainActor
    func testVariantCBuildsAPlan() throws {
        launch("C")
        let reading = app.buttons["first-run-area-reading"]
        XCTAssertTrue(reading.waitForExistence(timeout: 20), "The first question never appeared")
        keep("firstrun-C-01-areas")

        reading.tap()
        app.buttons["first-run-area-lessPhone"].tap()
        keep("firstrun-C-02-areas-picked")
        app.buttons["first-run-c-next"].tap()

        let evening = app.buttons["first-run-quiet-evening"]
        XCTAssertTrue(evening.waitForExistence(timeout: 5))
        keep("firstrun-C-03-quiet")
        evening.tap()

        let start = app.buttons["first-run-c-start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["first-run-plan-Read"].exists)
        XCTAssertTrue(app.switches["first-run-c-app-limit"].exists, "Less phone should offer an app limit")
        keep("firstrun-C-04-plan")

        // Leave one habit out; Today should not have it.
        flip(app.switches["first-run-plan-toggle-Learn"].firstMatch)
        keep("firstrun-C-05-plan-edited")
        start.tap()

        assertTodayShows(["Read", "No phone before bed"])
        XCTAssertFalse(app.buttons["habit-action-Learn"].exists, "A habit switched off reached Today")
        keep("firstrun-C-06-today", after: 1.5)
    }

    /// A again with the largest accessibility text size: every step stays usable.
    @MainActor
    func testVariantAAtAccessibilityTextSize() throws {
        launch("A", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        let read = app.buttons["first-run-chip-Read"]
        XCTAssertTrue(read.waitForExistence(timeout: 20))
        keep("firstrun-A-11-large-text-wall")

        read.tap()
        let start = app.buttons["first-run-a-start"]
        XCTAssertTrue(start.isHittable)
        start.tap()
        XCTAssertTrue(app.buttons["first-run-time-Read-Morning"].waitForExistence(timeout: 5))
        keep("firstrun-A-12-large-text-times")

        app.buttons["first-run-a-finish"].tap()
        assertTodayShows(["Read"])
        keep("firstrun-A-13-large-text-today", after: 1.5)
    }

    /// The debug switcher restarts the first run in another variant.
    @MainActor
    func testSwitcherRestartsInAnotherVariant() throws {
        launch("A")
        let toC = app.buttons["first-run-switch-C"]
        XCTAssertTrue(toC.waitForExistence(timeout: 20))
        toC.tap()
        XCTAssertTrue(app.buttons["first-run-area-reading"].waitForExistence(timeout: 5))
        app.buttons["first-run-switch-B"].tap()
        XCTAssertTrue(app.buttons["first-run-b-part-habit"].waitForExistence(timeout: 5))
    }

    // MARK: - Helpers

    @MainActor
    private func launch(_ variant: String, extra: [String] = []) {
        app.launchArguments = ["-demoOnboarding", "-firstRun", variant] + extra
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

    /// Taps a switch, and its knob side if the first tap missed, which happens on some systems.
    @MainActor
    private func flip(_ toggle: XCUIElement) {
        let before = toggle.value as? String
        toggle.tap()
        settle(0.4)
        if toggle.value as? String == before {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        }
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

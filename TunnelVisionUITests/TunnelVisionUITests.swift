import XCTest

/// Opens the app in demo mode (`TunnelVision/App/Demo/DemoMode.swift`) and walks it the way a
/// person would, keeping a screenshot of every screen. Demo mode has no account and no network,
/// so these run anywhere and leave nothing behind on the real backend.
///
/// Run with the `TunnelVisionWalkthrough` scheme:
///
///     xcodebuild test -project TunnelVision.xcodeproj -scheme TunnelVisionWalkthrough \
///       -destination 'platform=iOS Simulator,name=iPhone 17'
final class DemoWalkthroughTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// The seeded account: today's habits, logging progress, a habit's detail, and the other tabs.
    @MainActor
    func testSeededAppShowsHabitsAndTakesProgress() throws {
        app.launchArguments = ["-demo"]
        app.launch()

        // Today opens with the seeded habits that are still open.
        let water = app.buttons["habit-action-Drink water"]
        XCTAssertTrue(water.waitForExistence(timeout: 20), "Seeded habits never appeared on Today")
        XCTAssertEqual(water.label, "Add progress for Drink water")
        XCTAssertTrue(app.buttons["Read 20 pages"].exists)
        XCTAssertTrue(app.buttons["habit-action-Deep work"].exists)
        keep("01-today")

        // Logging a glass of water moves the habit forward, with no backend to accept it.
        let before = water.value as? String
        water.tap()
        keep("02-progress-logged", after: 1.5)
        XCTAssertNotEqual(water.value as? String, before, "Logging progress changed nothing")

        // A habit opens to its detail with history.
        app.buttons["Read 20 pages"].tap()
        keep("03-habit-detail", after: 2)
        closeDetail()

        app.tabBars.buttons["Leaderboard"].tap()
        XCTAssertTrue(app.staticTexts["noor"].waitForExistence(timeout: 10), "Leaderboard has no seeded friends")
        keep("04-leaderboard")

        app.tabBars.buttons["Profile"].tap()
        keep("05-profile", after: 2)

        app.tabBars.buttons["Limits"].tap()
        keep("06-limits", after: 2)
    }

    /// First run with nobody signed in: every onboarding screen up to the one that asks for an
    /// account. That screen is the first to need the backend, so the walk ends there.
    @MainActor
    func testOnboardingReachesSignUp() throws {
        app.launchArguments = ["-demoOnboarding"]
        app.launch()

        let start = app.buttons["onboarding-start"]
        XCTAssertTrue(start.waitForExistence(timeout: 20), "Onboarding hero never appeared")
        keep("onboarding-00-hero", after: 1.5)
        start.tap()

        let advance = ["Continue", "Next", "Get Started", "Let's go", "Allow", "Enable", "Not now", "Skip", "Maybe later"]
        var screen = 1
        var reachedSignUp = false
        var idle = 0

        for _ in 0..<60 {
            dismissSystemAlert()
            if app.buttons["Create account"].exists || app.buttons["Sign in with Apple"].exists {
                reachedSignUp = true
                break
            }

            if let button = advance.lazy.map({ self.app.buttons[$0].firstMatch }).first(where: { $0.exists && $0.isEnabled && $0.isHittable }) {
                keep(String(format: "onboarding-%02d", screen))
                screen += 1
                idle = 0
                button.tap()
            } else if let option = firstOption(excluding: advance) {
                // A question that needs an answer before it lets you on.
                idle = 0
                option.tap()
            } else {
                // A screen that moves on by itself, such as "Generating insights".
                idle += 1
                if idle > 15 { break }
            }
            settle(0.8)
        }

        keep(String(format: "onboarding-%02d-end", screen), after: 1)
        XCTAssertTrue(reachedSignUp, "Onboarding stopped before the sign-up screen")
    }

    // MARK: - Helpers

    /// The first answer on a question screen: a tappable button that is not navigation.
    @MainActor
    private func firstOption(excluding labels: [String]) -> XCUIElement? {
        let skip = Set(labels + ["Back", "Close", "Go back"])
        let buttons = app.buttons.allElementsBoundByIndex
        return buttons.first { $0.exists && $0.isHittable && $0.isEnabled && !skip.contains($0.label) && !$0.label.isEmpty }
    }

    /// Notification and Screen Time prompts belong to the system, not the app.
    @MainActor
    private func dismissSystemAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Don’t Allow", "Don't Allow", "Allow", "OK", "Continue"] {
            let button = springboard.alerts.buttons[label].firstMatch
            if button.exists { button.tap(); return }
        }
        for label in ["Continue without blocking", "OK", "Not now"] {
            let button = app.alerts.buttons[label].firstMatch
            if button.exists { button.tap(); return }
        }
    }

    @MainActor
    private func closeDetail() {
        for label in ["Back", "Close", "Done"] {
            let button = app.buttons[label].firstMatch
            if button.exists && button.isHittable { button.tap(); return }
        }
        app.swipeDown(velocity: .fast)
    }

    @MainActor
    private func settle(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [expectation(description: "settle")], timeout: seconds)
    }

    /// Attaches a screenshot to the test result once the screen has stopped moving.
    @MainActor
    private func keep(_ name: String, after delay: TimeInterval = 0.6) {
        settle(delay)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

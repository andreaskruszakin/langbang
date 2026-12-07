import XCTest

/// Measures cold launch and a fixed stretch of use on Today, in demo mode so nothing reaches the
/// backend. Run it before and after a performance change on the same simulator and compare the
/// averages Xcode prints; a single run on a simulator is too noisy to judge alone.
final class PerformanceTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Time from launch until the app answers input, five launches.
    @MainActor
    func testLaunchUntilResponsive() throws {
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options) {
            let app = XCUIApplication()
            app.launchArguments = ["-demo"]
            app.launch()
        }
    }

    /// CPU and wall time for ten seconds sitting on Today, then four swipes through the list.
    @MainActor
    func testTodayIdleAndScroll() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()
        XCTAssertTrue(app.buttons["habit-action-Drink water"].waitForExistence(timeout: 20))

        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTCPUMetric(application: app), XCTClockMetric()], options: options) {
            _ = XCTWaiter.wait(for: [expectation(description: "idle")], timeout: 10)
            app.swipeUp()
            app.swipeDown()
            app.swipeUp()
            app.swipeDown()
        }
    }
}

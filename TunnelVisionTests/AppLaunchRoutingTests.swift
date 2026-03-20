import XCTest
@testable import TunnelVision

final class AppLaunchRoutingTests: XCTestCase {
    func testResolveReturnsLoadingWhenAuthIsNotInitialized() {
        let state = AppLaunchRouting.resolve(
            isInitialized: false,
            isAuthenticated: false,
            hasCompletedOnboarding: false
        )

        XCTAssertEqual(state, .loading)
    }

    func testResolveReturnsAuthenticatedWhenSessionExists() {
        let state = AppLaunchRouting.resolve(
            isInitialized: true,
            isAuthenticated: true,
            hasCompletedOnboarding: false
        )

        XCTAssertEqual(state, .authenticated)
    }

    func testResolveReturnsUnauthenticatedWhenOnboardingWasCompleted() {
        let state = AppLaunchRouting.resolve(
            isInitialized: true,
            isAuthenticated: false,
            hasCompletedOnboarding: true
        )

        XCTAssertEqual(state, .unauthenticated)
    }

    func testResolveReturnsNeedsOnboardingForFirstLaunch() {
        let state = AppLaunchRouting.resolve(
            isInitialized: true,
            isAuthenticated: false,
            hasCompletedOnboarding: false
        )

        XCTAssertEqual(state, .needsOnboarding)
    }
}

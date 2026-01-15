import XCTest
@testable import TunnelVision

final class AuthFlowManagerTests: XCTestCase {
    override func setUp() async throws {
        // Ensure clean state before each test
        await MainActor.run {
            AuthStore.shared.reset()
            AuthFlowManager.shared.reset()
        }
    }

    func testUnauthenticatedResetsToLogin() async throws {
        await MainActor.run {
            AuthFlowManager.shared.currentState = .complete
            AuthStore.shared.update(isAuthenticated: false)
        }
        try await Task.sleep(nanoseconds: 200_000_000) // allow Combine to propagate
        let state = await MainActor.run { AuthFlowManager.shared.currentState }
        XCTAssertEqual(state, .login)
    }

    func testAuthenticatedThenSignedOutRoutesToLogin() async throws {
        await MainActor.run {
            AuthFlowManager.shared.currentState = .complete
            AuthStore.shared.update(isAuthenticated: true)
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        await MainActor.run {
            AuthStore.shared.update(isAuthenticated: false)
        }
        try await Task.sleep(nanoseconds: 200_000_000)
        let state = await MainActor.run { AuthFlowManager.shared.currentState }
        XCTAssertEqual(state, .login)
    }
}



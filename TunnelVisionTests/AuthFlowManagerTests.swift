import XCTest
@testable import TunnelVision

final class AuthFlowManagerTests: XCTestCase {
    override func setUp() async throws {
        // Ensure clean state before each test
        await MainActor.run {
            SupabaseManager.shared.isAuthenticated = false
            SupabaseManager.shared.currentUser = nil
            AuthFlowManager.shared.reset()
        }
    }

    func testUnauthenticatedResetsToLogin() async throws {
        await MainActor.run {
            AuthFlowManager.shared.currentState = .complete
            SupabaseManager.shared.isAuthenticated = false
        }
        try await Task.sleep(nanoseconds: 200_000_000) // allow Combine to propagate
        let state = await MainActor.run { AuthFlowManager.shared.currentState }
        XCTAssertEqual(state, .login)
    }

    func testAuthenticatedThenSignedOutRoutesToLogin() async throws {
        await MainActor.run {
            AuthFlowManager.shared.currentState = .complete
            SupabaseManager.shared.isAuthenticated = true
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        await MainActor.run {
            SupabaseManager.shared.isAuthenticated = false
        }
        try await Task.sleep(nanoseconds: 200_000_000)
        let state = await MainActor.run { AuthFlowManager.shared.currentState }
        XCTAssertEqual(state, .login)
    }
}



import XCTest
@testable import TunnelVision

final class AuthFlowManagerTests: XCTestCase {
    private var authStore: AuthStore!
    private var authFlowManager: AuthFlowManager!
    private var profileStatusProvider: MockProfileStatusProvider!

    override func setUp() async throws {
        // Ensure clean state before each test
        await MainActor.run {
            authStore = AuthStore()
            profileStatusProvider = MockProfileStatusProvider()
            authFlowManager = AuthFlowManager(
                authStore: authStore,
                profileStatusProvider: profileStatusProvider,
                visionProvider: MockVisionProvider()
            )
            authStore.reset()
            authFlowManager.reset()
        }
    }

    func testUnauthenticatedResetsToLogin() async throws {
        await MainActor.run {
            authFlowManager.currentState = .complete
            authStore.update(isAuthenticated: false)
        }
        try await Task.sleep(nanoseconds: 200_000_000) // allow observation to propagate
        let state = await MainActor.run { authFlowManager.currentState }
        XCTAssertEqual(state, .login)
    }

    func testAuthenticatedThenSignedOutRoutesToLogin() async throws {
        await MainActor.run {
            authFlowManager.currentState = .complete
            authStore.update(isAuthenticated: true)
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        await MainActor.run {
            authStore.update(isAuthenticated: false)
        }
        try await Task.sleep(nanoseconds: 200_000_000)
        let state = await MainActor.run { authFlowManager.currentState }
        XCTAssertEqual(state, .login)
    }
}

private struct MockProfileStatusProvider: ProfileStatusProviding {
    var status: ProfileService.ProfileStatus = .needsInfo

    func profileStatus(for id: UUID) async throws -> ProfileService.ProfileStatus {
        status
    }
}

@MainActor
private struct MockVisionProvider: OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?) {}
}

import XCTest
@testable import TunnelVision

final class AuthFlowManagerTests: XCTestCase {
    private var authStore: AuthStore!
    private var authFlowManager: AuthFlowManager!
    private var profileStatusProvider: MockProfileStatusProvider!

    override func setUp() async throws {
        await MainActor.run {
            authStore = AuthStore()
            profileStatusProvider = MockProfileStatusProvider()
            authFlowManager = AuthFlowManager(
                authStore: authStore,
                persistence: MockAuthPersistence(),
                profileStatusProvider: profileStatusProvider,
                visionProvider: MockVisionProvider()
            )
            authStore.signOut()
            authFlowManager.reset()
        }
    }

    func testContinueAdvancesToNextConfiguredStep() async throws {
        await MainActor.run {
            authFlowManager.currentState = .profileNotifications
            authFlowManager.continueOnboarding()
            XCTAssertEqual(authFlowManager.currentState, .profileStreak)
        }
    }

    func testSkipUsesConfiguredSkipTarget() async throws {
        await MainActor.run {
            authFlowManager.currentState = .profileNotifications
            authFlowManager.skipOnboardingStep()
            XCTAssertEqual(authFlowManager.currentState, .profileStreak)
        }
    }

    func testBackOnFirstStepDoesNotCompleteFlow() async throws {
        await MainActor.run {
            authFlowManager.currentState = .profileUsername
            authFlowManager.goBackOnboarding()
            XCTAssertEqual(authFlowManager.currentState, .profileUsername)
        }
    }

    func testFreeTrialPitchAdvancesToPaywallStep() async throws {
        await MainActor.run {
            authFlowManager.currentState = .profileOfferPitch
            authFlowManager.continueOnboarding()
            XCTAssertEqual(authFlowManager.currentState, .profilePaywall)
        }
    }

    func testContinueOnLastStepCompletesFlow() async throws {
        await MainActor.run {
            authFlowManager.currentState = .profileStreak
            authFlowManager.continueOnboarding()
            XCTAssertEqual(authFlowManager.currentState, .complete)
        }
    }

    func testUnauthenticatedResetsToLogin() async throws {
        await MainActor.run {
            authFlowManager.currentState = .complete
            authStore.signOut()
        }
        try await Task.sleep(nanoseconds: 200_000_000)
        let state = await MainActor.run { authFlowManager.currentState }
        XCTAssertEqual(state, .login)
    }
}

private struct MockProfileStatusProvider: ProfileStatusProviding {
    var status: ProfileStatus = .needsInfo

    func profileStatus(for id: UUID) async throws -> ProfileStatus {
        status
    }
}

private struct MockAuthPersistence: AuthPersistenceProtocol {
    func isProfileComplete(userId: UUID) -> Bool { false }
    func setProfileComplete(_ complete: Bool, userId: UUID) {}
    func clearProfileComplete(userId: UUID) {}
    func wasLegacyProfileComplete() -> Bool { false }
    func clearLegacyProfileComplete() {}
}

@MainActor
private struct MockVisionProvider: OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?) {}
}

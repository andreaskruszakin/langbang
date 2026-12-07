import XCTest
import UIKit
import Auth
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
            authFlowManager.currentState = .profileAppLimits
            authFlowManager.continueOnboarding()
            XCTAssertEqual(authFlowManager.currentState, .profileFoundersFeedback)
        }
    }

    func testSkipUsesConfiguredSkipTarget() async throws {
        await MainActor.run {
            authFlowManager.currentState = .profileAppLimits
            authFlowManager.skipOnboardingStep()
            XCTAssertEqual(authFlowManager.currentState, .profileFoundersFeedback)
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
        // setUp leaves the store signed out, and Observation skips assigning an equal state, so
        // sign in first to make the sign-out a real change.
        await MainActor.run {
            authStore.setAuthenticated(user: Auth.User(
                id: UUID(),
                appMetadata: [:],
                userMetadata: [:],
                aud: "authenticated",
                createdAt: Date(),
                updatedAt: Date()
            ))
        }
        await MainActor.run {
            authFlowManager.currentState = .complete
            authStore.signOut()
        }
        try await assertEventuallyMainActorState(.login)
    }

    @MainActor
    private func assertEventuallyMainActorState(
        _ expected: AuthState,
        timeoutNanoseconds: UInt64 = 1_000_000_000
    ) async throws {
        let deadline = ContinuousClock.now.advanced(by: .nanoseconds(Int64(timeoutNanoseconds)))
        while ContinuousClock.now < deadline {
            if authFlowManager.currentState == expected {
                return
            }

            await Task.yield()
        }

        XCTAssertEqual(authFlowManager.currentState, expected)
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
    func pendingOnboardingStepRawValue(userId: UUID) -> String? { nil }
    func setPendingOnboardingStepRawValue(_ stepRawValue: String?, userId: UUID) {}
    func clearPendingOnboardingStep(userId: UUID) {}
    func wasLegacyProfileComplete() -> Bool { false }
    func clearLegacyProfileComplete() {}
}

@MainActor
private struct MockVisionProvider: OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?) {}
}

@MainActor
final class ProfileManagerAvatarSyncTests: XCTestCase {
    func testUploadProfileImageUpdatesAvatarStoreForCurrentUser() async throws {
        let userID = UUID()
        let oldURL = "https://cdn.example.com/old-avatar.jpg"
        let newURL = URL(string: "https://cdn.example.com/new-avatar.jpg")!

        let authStore = AuthStore()
        authStore.setAuthenticated(user: makeAuthUser(id: userID, email: "profile@test.dev"))
        authStore.setProfile(
            AppUser(
                id: userID,
                username: "tester",
                displayName: "Tester",
                email: "profile@test.dev",
                phoneNumber: nil,
                profileImageUrl: oldURL,
                createdAt: Date(),
                updatedAt: Date(),
                isPremium: false,
                showHabitsOnPublicProfile: true,
                stats: UserStats()
            )
        )

        let avatarStore = AvatarStore()
        let mockService = MockProfileService(uploadedURL: newURL)
        let imageCache = MockImageCache()

        let manager = ProfileManager(
            store: authStore,
            service: mockService,
            imageCache: imageCache,
            avatarStore: avatarStore
        )

        let returnedURL = try await manager.uploadProfileImage(data: Data([0x1, 0x2, 0x3]))

        XCTAssertEqual(returnedURL, newURL.absoluteString)
        XCTAssertEqual(authStore.userProfile?.profileImageUrl, newURL.absoluteString)
        XCTAssertEqual(avatarStore.url(for: userID.uuidString), newURL.absoluteString)
        let updatedProfileImageURL = await mockService.latestUpdatedProfileImageURL()
        XCTAssertEqual(updatedProfileImageURL, newURL.absoluteString)
    }

    private func makeAuthUser(id: UUID, email: String?) -> Auth.User {
        Auth.User(
            id: id,
            appMetadata: [:],
            userMetadata: [:],
            aud: "authenticated",
            email: email,
            createdAt: Date(),
            updatedAt: Date()
        )
    }
}

private actor MockProfileService: ProfileServiceProtocol {
    let uploadedURL: URL
    private(set) var updatedProfileImageURL: String?

    init(uploadedURL: URL) {
        self.uploadedURL = uploadedURL
    }

    func fetchProfile(id: UUID) async throws -> AppUser? { nil }
    func fetchProfiles(ids: [UUID]) async throws -> [AppUser] { [] }
    func updateDisplayName(_ newDisplayName: String) async throws {}
    func updateUsername(_ newUsername: String) async throws {}
    func updateProfile(username: String, displayName: String) async throws {}
    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws {}
    func upsertProfile(username: String, displayName: String) async throws -> AppUser {
        AppUser(
            id: UUID(),
            username: username,
            displayName: displayName,
            email: "",
            phoneNumber: nil,
            profileImageUrl: nil,
            createdAt: Date(),
            updatedAt: Date(),
            isPremium: false,
            showHabitsOnPublicProfile: true,
            stats: UserStats()
        )
    }
    func uploadAvatar(_ imageData: Data, filePath: String) async throws -> URL { uploadedURL }
    func updateProfileImageURL(_ url: String) async throws { updatedProfileImageURL = url }
    func latestUpdatedProfileImageURL() -> String? { updatedProfileImageURL }
    func isUsernameAvailable(_ username: String) async throws -> Bool { true }
    func fetchHabitCompletionCount(userId: UUID) async throws -> Int { 0 }
    func profileStatus(for id: UUID) async throws -> ProfileStatus { .complete }
}

private final class MockImageCache: ImageCaching {
    func getImage(for url: String) -> UIImage? { nil }
    func cachedImage(for url: String) async -> UIImage? { nil }
    func setImage(_ image: UIImage, for url: String) {}
    func removeImage(for url: String) {}
    func clearCache() {}
    func downloadAndCache(url: String, offlineFallback: Bool, completion: @escaping (UIImage?) -> Void) {
        completion(nil)
    }
}

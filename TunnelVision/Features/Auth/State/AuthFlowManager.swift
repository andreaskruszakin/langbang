import SwiftUI
import Combine

// MARK: - Dependencies

protocol ProfileStatusProviding {
    func profileStatus(for id: UUID) async throws -> ProfileService.ProfileStatus
}

@MainActor
protocol OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?)
}

/// Possible states in the authentication/onboarding flow.
public enum AuthState: Equatable {
    case login              // Initial login/signup screen
    case passwordReset      // Reset password after recovery link
    case profileUsername    // Profile creation: username input
    case profileNotifications // Notification permission step
    case profileFriends     // Friend invite / Leaderboard mock step
    case addFriends         // Real contact integration step
    case profileGravity     // Focus scenario selection (falling chips)
    case profileScreenTime  // Screen Time permission step
    case profilePaywall     // Premium offer before streak
    case profileStreak      // Final streak start animation screen
    case complete           // Auth flow complete

    public var isProfileCreation: Bool {
        self == .profileUsername || self == .profileNotifications || self == .profileFriends || self == .addFriends || self == .profileGravity || self == .profileScreenTime || self == .profilePaywall || self == .profileStreak
    }
}

/// Manages authentication flow state and coordinates with auth/profile services.
@MainActor
public final class AuthFlowManager: ObservableObject {
    // MARK: - Persistence Keys
    
    private static let currentStateKey = "AuthFlowManager.currentState"
    private static let isProfileCompleteKey = "AuthFlowManager.isProfileComplete"

    // MARK: - Published State

    @Published public var currentState: AuthState = .login {
        didSet {
            #if DEBUG
            print("🔄 AuthFlowManager: \(oldValue) → \(currentState)")
            #endif
            // Persist completed state for cold launch
            if currentState == .complete {
                UserDefaults.standard.set(true, forKey: Self.isProfileCompleteKey)
            }
        }
    }
    
    /// True while checking profile status (prevents showing wrong UI)
    @Published public var isCheckingProfile: Bool = false

    /// User's display name (collected during profile creation)
    @Published public var username: String?
    
    /// User's selected vision/goal from gravity chips (e.g. "Get Fit", "Build Wealth")
    @Published public var selectedVision: String?
    
    /// User's selected vision emoji from gravity chips (e.g. "💪", "💰")
    @Published public var selectedVisionEmoji: String?

    // MARK: - Private

    private let authStore: AuthStore
    private let profileStatusProvider: ProfileStatusProviding
    private let visionProvider: OnboardingVisionProviding
    private var cancellables = Set<AnyCancellable>()
    private var isObservingAuth = false
    
    /// Returns true if profile was previously completed (offline fallback)
    private var wasProfileComplete: Bool {
        UserDefaults.standard.bool(forKey: Self.isProfileCompleteKey)
    }

    // MARK: - Init

    init(
        authStore: AuthStore,
        profileStatusProvider: ProfileStatusProviding,
        visionProvider: OnboardingVisionProviding
    ) {
        self.authStore = authStore
        self.profileStatusProvider = profileStatusProvider
        self.visionProvider = visionProvider
        // ✅ Restore state from persistence on cold launch
        if wasProfileComplete {
            currentState = .complete
            #if DEBUG
            print("🔄 AuthFlowManager: Restored .complete from persistence")
            #endif
        }
        observeAuthState()
    }
    
    /// Clears persisted state (call on sign out)
    public func clearPersistedState() {
        UserDefaults.standard.removeObject(forKey: Self.isProfileCompleteKey)
    }

    // MARK: - Auth State Observation

    private func observeAuthState() {
        guard !isObservingAuth else { return }
        isObservingAuth = true
        authStore.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isAuthenticated in
                self?.handleAuthChange(isAuthenticated: isAuthenticated)
            }
            .store(in: &cancellables)
    }

    private func handleAuthChange(isAuthenticated: Bool) {
        // If we're in the middle of password reset, don't auto-redirect
        if currentState == .passwordReset { return }
        
        // ✅ If already in profile creation flow, don't interrupt it
        // (profile exists but user hasn't completed onboarding yet)
        if currentState.isProfileCreation { return }
        
        if isAuthenticated {
            // ✅ Set isCheckingProfile immediately to prevent UI flash
            // This ensures TunnelVisionApp shows placeholder while we check
            isCheckingProfile = true
            checkUserProfileStatus()
            return
        }

        // Always reset when unauthenticated to avoid blank states.
        reset()
    }

    // MARK: - Profile Status Check

    private func checkUserProfileStatus() {
        guard let userId = authStore.currentUser?.id else {
            currentState = .login
            isCheckingProfile = false
            return
        }
        
        // ✅ Keep isCheckingProfile = true (set in handleAuthChange)
        // Don't set currentState here - wait for async result to avoid race condition

        Task { [weak self] in
            guard let self else { return }
            do {
                let status = try await profileStatusProvider.profileStatus(for: userId)
                self.isCheckingProfile = false
                switch status {
                case .needsInfo:
                    self.currentState = .profileUsername
                case .complete:
                    self.currentState = .complete
                }
            } catch {
                self.isCheckingProfile = false
                #if DEBUG
                print("⚠️ AuthFlowManager: Profile check failed: \(error.localizedDescription)")
                #endif
                // Network failed - use cached state as offline fallback
                if authStore.isAuthenticated {
                    if self.wasProfileComplete {
                        #if DEBUG
                        print("📶 AuthFlowManager: Using cached complete state (offline)")
                        #endif
                        self.currentState = .complete
                    } else {
                        #if DEBUG
                        print("📶 AuthFlowManager: No cached state, assuming profile needed")
                        #endif
                        self.currentState = .profileUsername
                    }
                } else {
                    self.currentState = .login
                }
            }
        }
    }

    // MARK: - Flow Progression

    /// Advance to notification permission step.
    func proceedToNotificationPermission(username: String) {
        self.username = username
        currentState = .profileNotifications
    }
    
    /// Advance to friend invite step.
    func proceedToFriendInvite() {
        currentState = .profileFriends
    }

    /// Advance to add friends (contacts) step.
    func proceedToAddFriends() {
        currentState = .addFriends
    }

    /// Advance to gravity chips (focus scenario) step.
    func proceedToGravity() {
        currentState = .profileGravity
    }

    /// Advance to Screen Time permission step.
    func proceedToScreenTime() {
        currentState = .profileScreenTime
    }
    
    /// Advance to Paywall step.
    func proceedToPaywall() {
        currentState = .profilePaywall
    }
    
    /// Advance to Streak Start screen.
    func proceedToStreakStart() {
        currentState = .profileStreak
    }

    /// Complete the entire auth/onboarding flow.
    func completeProfileCreation() {
        // ✅ Pass the user's vision selection to VisionService
        // This will be used when creating their first vision (instead of default "Better Me")
        visionProvider.setOnboardingVision(
            name: selectedVision,
            emoji: selectedVisionEmoji
        )
        
        #if DEBUG
        if let name = selectedVision, let emoji = selectedVisionEmoji {
            print("🎯 [AuthFlow] Completing with selected vision: \(emoji) \(name)")
        } else {
            print("🎯 [AuthFlow] Completing with default vision (Better Me)")
        }
        #endif
        
        currentState = .complete
    }

    /// Reset flow to initial state.
    func reset() {
        currentState = .login
        username = nil
        selectedVision = nil
        selectedVisionEmoji = nil
        clearPersistedState()
    }
}

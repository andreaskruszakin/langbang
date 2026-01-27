import SwiftUI
import Observation

// MARK: - Dependencies

public enum ProfileStatus {
    case complete
    case needsInfo
}

protocol ProfileStatusProviding {
    func profileStatus(for id: UUID) async throws -> ProfileStatus
}

@MainActor
public protocol OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?)
}

/// Manages authentication flow state and coordinates with auth/profile services.
@MainActor
@Observable
public final class AuthFlowManager {
    private enum Keys {
        static let isProfileComplete = "AuthFlowManager.isProfileComplete"
    }

    public var currentState: AuthState = .login {
        didSet {
            // Persist completed state for cold launch
            if currentState == .complete, let userId = authStore.currentUser?.id ?? lastUserId {
                UserDefaults.standard.set(true, forKey: profileCompletionKey(for: userId))
            }
        }
    }

    public var sessionData = OnboardingSessionData()

    public var isCheckingProfile: Bool {
        currentState == .checkingProfile
    }

    private let authStore: AuthStore
    private let profileStatusProvider: ProfileStatusProviding
    private let visionProvider: OnboardingVisionProviding
    private var lastUserId: UUID?
    
    private var wasProfileComplete: Bool {
        guard let userId = authStore.currentUser?.id ?? lastUserId else { return false }
        return UserDefaults.standard.bool(forKey: profileCompletionKey(for: userId))
    }

    init(
        authStore: AuthStore,
        profileStatusProvider: ProfileStatusProviding,
        visionProvider: OnboardingVisionProviding
    ) {
        self.authStore = authStore
        self.profileStatusProvider = profileStatusProvider
        self.visionProvider = visionProvider
        self.lastUserId = AuthSessionManager.lastAuthenticatedUserId()
        
        migrateLegacyProfileFlag()
        
        // Restore known state synchronously
        if let userId = lastUserId,
           UserDefaults.standard.bool(forKey: profileCompletionKey(for: userId)) {
            self.currentState = .complete
        }
        
        observeAuthState()
        handleAuthChange(isAuthenticated: authStore.isAuthenticated)
        handleProfileUpdate(isAuthenticated: authStore.isAuthenticated, profile: authStore.userProfile)
    }
    
    private func observeAuthState() {
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = authStore.isAuthenticated
            _ = authStore.userProfile
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.handleAuthChange(isAuthenticated: self.authStore.isAuthenticated)
                self.handleProfileUpdate(isAuthenticated: self.authStore.isAuthenticated, profile: self.authStore.userProfile)
                self.observeAuthState()
            }
        }
    }

    private func handleAuthChange(isAuthenticated: Bool) {
        if !isAuthenticated {
            if currentState != .login { reset() }
            return
        }
        
        if let userId = authStore.currentUser?.id {
            lastUserId = userId
        }

        // Avoid re-triggering check if we are already in the flow or complete
        guard currentState == .login else { return }
        
        if let profile = authStore.userProfile, isProfileComplete(profile) {
            currentState = .complete
            return
        }
        
        currentState = .checkingProfile
        checkUserProfileStatus()
    }

    private func handleProfileUpdate(isAuthenticated: Bool, profile: UserProfile?) {
        guard isAuthenticated else { return }
        guard currentState == .login || currentState == .checkingProfile else { return }
        guard let profile else { return }

        if isProfileComplete(profile) {
            currentState = .complete
        }
    }

    private func isProfileComplete(_ profile: UserProfile) -> Bool {
        let username = profile.username.trimmed
        let displayName = profile.displayName.trimmed
        let isDefaultUsername = username.lowercased().hasPrefix("user_")
        let isDefaultDisplay: Bool = {
            let lowered = displayName.lowercased()
            return lowered.isEmpty || lowered == "new user"
        }()
        return (!username.isEmpty) && (!displayName.isEmpty) && !isDefaultUsername && !isDefaultDisplay
    }

    private func checkUserProfileStatus() {
        guard let userId = authStore.currentUser?.id else {
            currentState = .login
            return
        }

        Task {
            do {
                let status = try await profileStatusProvider.profileStatus(for: userId)
                switch status {
                case .needsInfo:
                    self.currentState = .profileUsername
                case .complete:
                    self.currentState = .complete
                }
            } catch {
                // Offline fallback: use persisted state
                self.currentState = wasProfileComplete ? .complete : .profileUsername
            }
        }
    }

    // MARK: - Flow Progression

    public var selectedVision: String {
        sessionData.selectedVision ?? ""
    }

    public func proceedToGravity() {
        proceed(to: .profileGravity)
    }

    public func proceedToPaywall() {
        proceed(to: .profilePaywall)
    }

    public func proceed(to nextState: AuthState) {
        self.currentState = nextState
    }

    public func proceedToStreakStart() {
        self.currentState = .profileStreak
    }

    public func refreshIfAuthenticated() {
        guard authStore.isAuthenticated else { return }
        if currentState == .login || currentState == .checkingProfile {
            currentState = .checkingProfile
            checkUserProfileStatus()
        }
    }

    public func completeProfileCreation() {
        visionProvider.setOnboardingVision(
            name: sessionData.selectedVision,
            emoji: sessionData.selectedVisionEmoji
        )
        currentState = .complete
    }

    public func reset() {
        currentState = .login
        sessionData = OnboardingSessionData()
        UserDefaults.standard.removeObject(forKey: Keys.isProfileComplete)
        lastUserId = nil
    }

    private func profileCompletionKey(for userId: UUID) -> String {
        "\(Keys.isProfileComplete).\(userId.uuidString)"
    }
    
    private func migrateLegacyProfileFlag() {
        guard UserDefaults.standard.bool(forKey: Keys.isProfileComplete) else { return }
        if let userId = lastUserId {
            UserDefaults.standard.set(true, forKey: profileCompletionKey(for: userId))
        }
        UserDefaults.standard.removeObject(forKey: Keys.isProfileComplete)
    }
}

import SwiftUI
import Combine

// MARK: - Dependencies

public enum ProfileStatus {
    case complete
    case needsInfo
}

protocol ProfileStatusProviding {
    func profileStatus(for id: UUID) async throws -> ProfileStatus
}

@MainActor
protocol OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?)
}

/// Manages authentication flow state and coordinates with auth/profile services.
@MainActor
public final class AuthFlowManager: ObservableObject {
    private enum Keys {
        static let isProfileComplete = "AuthFlowManager.isProfileComplete"
    }

    @Published public var currentState: AuthState = .login {
        didSet {
            // Persist completed state for cold launch
            if currentState == .complete {
                UserDefaults.standard.set(true, forKey: Keys.isProfileComplete)
            }
        }
    }

    @Published public var sessionData = OnboardingSessionData()

    public var isCheckingProfile: Bool {
        currentState == .checkingProfile
    }

    private let authStore: AuthStore
    private let profileStatusProvider: ProfileStatusProviding
    private let visionProvider: OnboardingVisionProviding
    private var cancellables = Set<AnyCancellable>()
    
    private var wasProfileComplete: Bool {
        UserDefaults.standard.bool(forKey: Keys.isProfileComplete)
    }

    init(
        authStore: AuthStore,
        profileStatusProvider: ProfileStatusProviding,
        visionProvider: OnboardingVisionProviding
    ) {
        self.authStore = authStore
        self.profileStatusProvider = profileStatusProvider
        self.visionProvider = visionProvider
        
        // Restore known state synchronously
        if UserDefaults.standard.bool(forKey: Keys.isProfileComplete) {
            self.currentState = .complete
        }
        
        observeAuthState()
    }
    
    private func observeAuthState() {
        authStore.isAuthenticatedPublisher
            .sink { [weak self] isAuthenticated in
                self?.handleAuthChange(isAuthenticated: isAuthenticated)
            }
            .store(in: &cancellables)
    }

    private func handleAuthChange(isAuthenticated: Bool) {
        if !isAuthenticated {
            if currentState != .login { reset() }
            return
        }

        // Avoid re-triggering check if we are already in the flow or complete
        guard currentState == .login else { return }
        
        currentState = .checkingProfile
        checkUserProfileStatus()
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
    }
}

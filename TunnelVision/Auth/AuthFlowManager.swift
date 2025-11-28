import SwiftUI
import Combine

/// Possible states in the authentication/onboarding flow.
public enum AuthState: Equatable {
    case login              // Initial login/signup screen
    case profileName        // Profile creation: name input
    case profileUsername    // Profile creation: username input
    case profileNotifications // Notification permission step
    case complete           // Auth flow complete

    public var isProfileCreation: Bool {
        self == .profileName || self == .profileUsername || self == .profileNotifications
    }
}

/// Manages authentication flow state and coordinates with SupabaseManager.
public final class AuthFlowManager: ObservableObject {
    // MARK: - Singleton

    public static let shared = AuthFlowManager()

    // MARK: - Published State

    @Published public var currentState: AuthState = .login {
        didSet {
            #if DEBUG
            print("🔄 AuthFlowManager: \(oldValue) → \(currentState)")
            #endif
        }
    }

    /// User's display name (collected during profile creation)
    @Published public var displayName: String?

    /// User's chosen username (collected during profile creation)
    @Published public var username: String?

    // MARK: - Private

    private let supabaseManager = SupabaseManager.shared
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init

    private init() {
        observeAuthState()
    }

    // MARK: - Auth State Observation

    private func observeAuthState() {
        supabaseManager.$isAuthenticated
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isAuthenticated in
                self?.handleAuthChange(isAuthenticated: isAuthenticated)
            }
            .store(in: &cancellables)
    }

    private func handleAuthChange(isAuthenticated: Bool) {
        if isAuthenticated {
            checkUserProfileStatus()
        } else {
            // Only reset if not mid-flow
            guard !currentState.isProfileCreation, currentState != .complete else {
                #if DEBUG
                print("🔒 AuthFlowManager: Mid-flow, skipping reset")
                #endif
                return
            }
            currentState = .login
        }
    }

    // MARK: - Profile Status Check

    private func checkUserProfileStatus() {
        guard let userId = supabaseManager.currentUser?.id.description else {
            currentState = .login
            return
        }

        supabaseManager.checkIfUserProfileExists(userId: userId) { [weak self] success, message in
            guard let self else { return }

            if success {
                if message == "profile_needed" {
                    self.currentState = .profileName
                } else {
                    self.currentState = .complete
                }
            } else {
                #if DEBUG
                print("⚠️ AuthFlowManager: Profile check failed: \(message ?? "unknown")")
                #endif
                self.currentState = .login
            }
        }
    }

    // MARK: - Flow Progression

    /// Advance to username step with the provided display name.
    func progressToUsername(displayName: String) {
        self.displayName = displayName
        currentState = .profileUsername
    }

    /// Advance to notification permission step.
    func proceedToNotificationPermission(username: String) {
        self.username = username
        currentState = .profileNotifications
    }

    /// Complete the entire auth/onboarding flow.
    func completeProfileCreation() {
        currentState = .complete
    }

    /// Reset flow to initial state.
    func reset() {
        currentState = .login
        displayName = nil
        username = nil
    }
}


import SwiftUI
import Combine

/// Possible states in the authentication/onboarding flow.
public enum AuthState: Equatable {
    case login              // Initial login/signup screen
    case passwordReset      // Reset password after recovery link
    case profileUsername    // Profile creation: username input
    case profileNotifications // Notification permission step
    case complete           // Auth flow complete

    public var isProfileCreation: Bool {
        self == .profileUsername || self == .profileNotifications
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
        // If we're in the middle of password reset, don't auto-redirect
        if currentState == .passwordReset { return }
        
        if isAuthenticated {
            checkUserProfileStatus()
            return
        }

        // Always reset when unauthenticated to avoid blank states.
        reset()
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
                self.currentState = (message == "profile_needed") ? .profileUsername : .complete
            } else {
                #if DEBUG
                print("⚠️ AuthFlowManager: Profile check failed: \(message ?? "unknown")")
                #endif
                // If we're authenticated but profile check failed (likely offline),
                // assume profile is complete rather than kicking user to login.
                // They'll get proper state on next successful check.
                if self.supabaseManager.isAuthenticated {
                    #if DEBUG
                    print("📶 AuthFlowManager: Assuming complete (offline fallback)")
                    #endif
                    self.currentState = .complete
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

    /// Complete the entire auth/onboarding flow.
    func completeProfileCreation() {
        currentState = .complete
    }

    /// Reset flow to initial state.
    func reset() {
        currentState = .login
        username = nil
    }
}


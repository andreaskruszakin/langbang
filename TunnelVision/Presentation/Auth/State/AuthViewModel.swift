import SwiftUI
import Observation

/// Shared ViewModel for authentication screens.
/// Handles validation, API calls, and state management for login/signup/reset flows.
@MainActor
@Observable
final class AuthViewModel {
    // MARK: - Form Fields (Unified)
    
    var email: String = ""
    var password: String = ""
    var username: String = ""
    
    // MARK: - Reset Specific Fields
    var newPassword: String = ""
    var confirmPassword: String = ""
    
    // MARK: - UI State
    
    var isLoading: Bool = false
    var errorMessage: String?
    var successMessage: String?
    
    // MARK: - Dependencies
    
    private let authManager: AuthManagerProtocol
    private let authFlowManager: AuthFlowManagerProtocol
    private let profileManager: ProfileManagerProtocol
    private let keyboardDismisser: KeyboardDismissingProtocol
    private let authStore: AuthStoreProtocol
    private let notificationAuthorizationService: NotificationAuthorizationProviding
    private let remoteNotificationRegistrar: RemoteNotificationRegisteringProtocol
    private let screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol
    private let isRunningPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    // MARK: - Init

    init(
        authManager: AuthManagerProtocol,
        authFlowManager: AuthFlowManagerProtocol,
        profileManager: ProfileManagerProtocol,
        keyboardDismisser: KeyboardDismissingProtocol,
        authStore: AuthStoreProtocol,
        notificationAuthorizationService: NotificationAuthorizationProviding,
        remoteNotificationRegistrar: RemoteNotificationRegisteringProtocol,
        screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol
    ) {
        self.authManager = authManager
        self.authFlowManager = authFlowManager
        self.profileManager = profileManager
        self.keyboardDismisser = keyboardDismisser
        self.authStore = authStore
        self.notificationAuthorizationService = notificationAuthorizationService
        self.remoteNotificationRegistrar = remoteNotificationRegistrar
        self.screenTimeAuthorizationService = screenTimeAuthorizationService
    }
    
    // MARK: - Validation Delegates
    
    var isEmailValid: Bool {
        AuthValidator.isEmailValid(email)
    }
    
    var isPasswordValid: Bool {
        AuthValidator.isPasswordValid(password)
    }
    
    var isUsernameValid: Bool {
        AuthValidator.isUsernameValid(username)
    }
    
    var canCreateAccount: Bool {
        isEmailValid && isPasswordValid && !isLoading
    }
    
    var canSignIn: Bool {
        !email.isBlank && !password.isEmpty && !isLoading
    }
    
    var canSubmitReset: Bool {
        !newPassword.isEmpty && AuthValidator.isPasswordValid(newPassword) && newPassword == confirmPassword && !isLoading
    }
    
    // MARK: - Primary Actions
    
    /// Create a new account with email and password
    func createAccount() {
        guard canCreateAccount else {
            errorMessage = isEmailValid ? "Password must be at least \(AuthConstants.minPasswordLength) characters." : "Enter a valid email address."
            return
        }
        
        let trimmedEmail = email.trimmed
        performAuthAction {
            _ = try await self.authManager.signUp(email: trimmedEmail, password: self.password)
        }
    }
    
    /// Sign in with existing email and password
    func signIn() {
        guard canSignIn else {
            errorMessage = email.isBlank ? "Email is required." : "Password is required."
            return
        }
        
        let trimmedEmail = email.trimmed
        performAuthAction {
            _ = try await self.authManager.signIn(email: trimmedEmail, password: self.password)
            // AuthFlowManager observes auth/profile state and routes to the right screen.
        }
    }
    
    /// Sign in/up with Apple
    func signInWithApple() {
        performAuthAction {
            _ = try await self.authManager.signInWithApple()
            // Profile status check is now handled automatically by AuthFlowManager observing the store
        }
    }
    
    // MARK: - Reset Actions
    
    /// Send password reset email
    func sendPasswordReset() {
        let trimmed = email.trimmed
        guard !trimmed.isEmpty else {
            errorMessage = "Please enter your email address."
            return
        }
        
        performAuthAction {
            try await self.authManager.sendPasswordReset(email: trimmed)
            self.successMessage = "Check your email for a reset link."
        }
    }
    
    /// Update password (called from ResetPasswordView)
    func updatePassword() {
        guard canSubmitReset else {
            if !AuthValidator.isPasswordValid(newPassword) { 
                errorMessage = "Password must be at least \(AuthConstants.minPasswordLength) characters." 
            }
            else if newPassword != confirmPassword { 
                errorMessage = "Passwords do not match." 
            }
            return
        }
        
        performAuthAction {
            try await self.authManager.updatePassword(self.newPassword)
            self.successMessage = "Password updated. Signing you in…"
            self.authFlowManager.proceed(to: .complete)
        }
    }
    
    // MARK: - Profile Actions
    
    /// Create user profile with username
    func createProfile() {
        let trimmedUsername = username.trimmed
        guard !trimmedUsername.isEmpty else {
            errorMessage = "Please enter a username."
            return
        }

        if isRunningPreview {
            errorMessage = nil
            authFlowManager.sessionData.username = trimmedUsername
            authFlowManager.continueOnboarding()
            return
        }
        
        isLoading = true
        errorMessage = nil
        hideKeyboard()
        
        Task {
            do {
                _ = try await profileManager.createUserProfile(username: trimmedUsername, displayName: trimmedUsername)
                authFlowManager.sessionData.username = trimmedUsername
                authFlowManager.continueOnboarding()
            } catch {
                if shouldForceSignOutAfterProfileCreationError(error) {
                    try? await authManager.signOut()
                    authFlowManager.reset()
                    self.errorMessage = "Your session expired. Please sign in again."
                } else {
                    self.errorMessage = error.asDomainError.localizedDescription
                }
            }
            self.isLoading = false
        }
    }

    func captureOnboardingAnswerProfile(_ profile: OnboardingAnswerProfile) {
        authFlowManager.sessionData.answerProfile = profile
    }

    func requestNotificationPermission() async {
        let granted = await notificationAuthorizationService.requestAuthorization(options: [.alert, .sound, .badge])
        if granted {
            remoteNotificationRegistrar.registerForRemoteNotifications()
        }
    }

    func requestNotificationPermissionAndContinueOnboarding() {
        Task {
            await requestNotificationPermission()
            authFlowManager.continueOnboarding()
        }
    }

    func requestScreenTimePermission() async -> Bool {
        do {
            try await screenTimeAuthorizationService.requestAuthorization()
        } catch {
            return screenTimeAuthorizationService.authorizationStatus == .approved
        }

        return screenTimeAuthorizationService.authorizationStatus == .approved
    }

    func resetIfUnauthenticatedAfterCompletion() {
        if !authStore.isAuthenticated {
            authFlowManager.reset()
        }
    }
    
    /// Clear all form fields and errors
    func reset() {
        email = ""
        password = ""
        username = ""
        newPassword = ""
        confirmPassword = ""
        errorMessage = nil
        successMessage = nil
        isLoading = false
    }
    
    // MARK: - Private Helpers
    
    private func performAuthAction(_ action: @escaping () async throws -> Void) {
        isLoading = true
        errorMessage = nil
        hideKeyboard()
        
        Task {
            do {
                try await action()
            } catch {
                let mapped = error.asDomainError
                if mapped != .canceled {
                    self.errorMessage = mapped.errorDescription ?? mapped.localizedDescription
                }
            }
            self.isLoading = false
        }
    }
    
    private func hideKeyboard() {
        keyboardDismisser.dismissKeyboard()
    }

    private func shouldForceSignOutAfterProfileCreationError(_ error: Error) -> Bool {
        let message = "\(error)".lowercased()
        return message.contains("user_profiles_auth_fk")
            || message.contains("violates foreign key constraint")
            || message.contains("session from session_id claim")
            || message.contains("user not found")
    }
}

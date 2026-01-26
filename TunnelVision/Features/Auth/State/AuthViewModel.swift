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
    
    private let authManager: AuthSessionManager
    private let authFlowManager: AuthFlowManager
    private let keychain: KeychainStoring
    private let profileManager: ProfileManager
    private let keyboardDismisser: KeyboardDismissing

    // MARK: - Init

    init(
        dependencies: AppDependencies,
        authFlowManager: AuthFlowManager? = nil,
        keychain: KeychainStoring? = nil,
        keyboardDismisser: KeyboardDismissing? = nil
    ) {
        self.authManager = dependencies.authManager
        self.authFlowManager = authFlowManager ?? dependencies.authFlowManager
        self.keychain = keychain ?? dependencies.keychainStore
        self.profileManager = dependencies.profileManager
        self.keyboardDismisser = keyboardDismisser ?? dependencies.keyboardDismisser
        preloadSavedCredentials()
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
            self.persistCredentials(email: trimmedEmail, password: self.password)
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
            self.persistCredentials(email: trimmedEmail, password: self.password)
            self.authFlowManager.proceed(to: .complete)
        }
    }
    
    /// Sign in/up with Apple
    func signInWithApple() {
        performAuthAction {
            _ = try await self.authManager.signInWithApple()
            // Profile status check is now handled automatically by AuthFlowManager observing the store
            self.keychain.clear()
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
        
        isLoading = true
        errorMessage = nil
        hideKeyboard()
        
        Task {
            do {
                _ = try await profileManager.createUserProfile(username: trimmedUsername, displayName: trimmedUsername)
                authFlowManager.sessionData.username = trimmedUsername
                authFlowManager.proceed(to: .profileNotifications)
            } catch {
                self.errorMessage = AuthError.map(error).localizedDescription
            }
            self.isLoading = false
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
        
        Task {
            do {
                try await action()
            } catch {
                let mapped = AuthError.map(error)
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

    private func persistCredentials(email: String, password: String) {
        guard !email.isEmpty, !password.isEmpty else { return }
        keychain.save(credentials: .init(email: email, password: password))
    }

    private func preloadSavedCredentials() {
        guard let saved = keychain.load() else { return }
        email = saved.email
        password = saved.password
    }
}

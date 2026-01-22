import SwiftUI
import Combine

/// Shared ViewModel for authentication screens.
/// Handles validation, API calls, and state management for login/signup/reset flows.
@MainActor
final class AuthViewModel: ObservableObject {
    // MARK: - Form Fields (Unified)
    
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var username: String = ""
    
    // MARK: - Reset Specific Fields
    @Published var newPassword: String = ""
    @Published var confirmPassword: String = ""
    
    // MARK: - UI State
    
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var successMessage: String?
    
    // MARK: - Dependencies
    
    private let authManager: AuthSessionManager
    private let authFlowManager: AuthFlowManager
    private let keychain: KeychainStore
    private let profileManager: ProfileManager

    // MARK: - Init

    init(
        dependencies: AppDependencies,
        authFlowManager: AuthFlowManager? = nil,
        keychain: KeychainStore? = nil
    ) {
        self.authManager = dependencies.authManager
        self.authFlowManager = authFlowManager ?? dependencies.authFlowManager
        self.keychain = keychain ?? .shared
        self.profileManager = dependencies.profileManager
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
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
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

import SwiftUI
import Combine

/// Shared ViewModel for authentication screens.
/// Handles validation, API calls, and state management for login/signup flows.
@MainActor
final class AuthViewModel: ObservableObject {
    // MARK: - Form Fields
    
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var username: String = ""
    
    // MARK: - State
    
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var successMessage: String?
    
    // MARK: - Dependencies
    
    private let supabaseManager: SupabaseManager
    private let authFlowManager: AuthFlowManager
    private let keychain: KeychainStore

    // MARK: - Init

    init(
        supabaseManager: SupabaseManager? = nil,
        authFlowManager: AuthFlowManager? = nil,
        keychain: KeychainStore? = nil
    ) {
        if let supabaseManager {
            self.supabaseManager = supabaseManager
        } else {
            self.supabaseManager = .shared
        }
        
        if let authFlowManager {
            self.authFlowManager = authFlowManager
        } else {
            self.authFlowManager = .shared
        }
        
        if let keychain {
            self.keychain = keychain
        } else {
            self.keychain = .shared
        }
        preloadSavedCredentials()
    }
    
    // MARK: - Validation
    
    var isEmailValid: Bool {
        let trimmed = email.trimmed
        guard !trimmed.isEmpty else { return false }
        let pattern = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
        return trimmed.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
    
    var isPasswordValid: Bool {
        password.count >= 6
    }
    
    var isUsernameValid: Bool {
        !username.trimmed.isEmpty
    }
    
    var canCreateAccount: Bool {
        isEmailValid && isPasswordValid && !isLoading
    }
    
    var canSignIn: Bool {
        !email.trimmed.isEmpty &&
        !password.isEmpty &&
        !isLoading
    }
    
    // MARK: - Actions
    
    /// Create a new account with email and password
    func createAccount() {
        guard canCreateAccount else {
            if !isEmailValid {
                errorMessage = "Enter a valid email address."
            } else if !isPasswordValid {
                errorMessage = "Password must be at least 6 characters."
            }
            return
        }
        
        let trimmedEmail = email.trimmed
        isLoading = true
        errorMessage = nil
        
        supabaseManager.signUp(email: trimmedEmail, password: password) { [weak self] success, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isLoading = false
                if !success {
                    self.errorMessage = self.mapAuthError(error)
                } else {
                    self.persistCredentials(email: trimmedEmail, password: self.password)
                }
                // AuthFlowManager handles navigation on success
            }
        }
    }
    
    /// Sign in with existing email and password
    func signIn() {
        guard canSignIn else {
            if email.trimmed.isEmpty {
                errorMessage = "Email is required."
            } else if password.isEmpty {
                errorMessage = "Password is required."
            }
            return
        }
        
        let trimmedEmail = email.trimmed
        isLoading = true
        errorMessage = nil
        
        supabaseManager.signIn(email: trimmedEmail, password: password) { [weak self] success, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isLoading = false
                if !success {
                    self.errorMessage = self.mapAuthError(error)
                } else {
                    self.persistCredentials(email: trimmedEmail, password: self.password)
                }
            }
        }
    }
    
    /// Sign in/up with Apple
    func signInWithApple() {
        isLoading = true
        errorMessage = nil
        
        supabaseManager.signInWithApple { [weak self] success, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isLoading = false
                if !success {
                    self.errorMessage = self.mapAuthError(error)
                } else {
                    // Clear stored password when Apple sign-in succeeds.
                    self.keychain.clear()
                }
            }
        }
    }
    
    /// Send password reset email
    func sendPasswordReset() {
        let trimmed = email.trimmed
        guard !trimmed.isEmpty else {
            errorMessage = "Please enter your email address."
            return
        }
        
        isLoading = true
        errorMessage = nil
        successMessage = nil
        
        supabaseManager.sendPasswordReset(email: trimmed) { [weak self] success, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isLoading = false
                if success {
                    self.successMessage = "Check your email for a reset link."
                } else {
                    self.errorMessage = self.mapAuthError(error)
                }
            }
        }
    }
    
    /// Create user profile with username (and use username as display name)
    func createProfile() {
        let trimmedUsername = username.trimmed
        guard !trimmedUsername.isEmpty else {
            errorMessage = "Please enter a username."
            return
        }
        
        isLoading = true
        errorMessage = nil
        hideKeyboard()
        
        supabaseManager.createUserProfile(username: trimmedUsername, displayName: trimmedUsername) { [weak self] success, error in
            Task { @MainActor in
                self?.isLoading = false
                if success {
                    self?.authFlowManager.proceedToNotificationPermission(username: trimmedUsername)
                } else {
                    self?.errorMessage = error ?? "Failed to create profile. Please try again."
                }
            }
        }
    }
    
    /// Clear all form fields and errors
    func reset() {
        email = ""
        password = ""
        username = ""
        errorMessage = nil
        successMessage = nil
        isLoading = false
    }
    
    // MARK: - Helpers
    
    private func hideKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil, from: nil, for: nil
        )
    }

    /// Maps Supabase/auth errors to user-friendly copy.
    private func mapAuthError(_ raw: String?) -> String {
        guard let raw = raw, !raw.isEmpty else { return "Something went wrong. Please try again." }
        let lower = raw.lowercased()
        if lower.contains("email") && lower.contains("not confirmed") {
            return "Check your email to confirm your account, then sign in."
        }
        if lower.contains("invalid login") || lower.contains("invalid credentials") {
            return "Invalid email or password."
        }
        if lower.contains("user already registered") || lower.contains("already exists") {
            return "An account with this email already exists. Try signing in."
        }
        if lower.contains("rate limit") {
            return "Too many attempts. Please wait a moment and try again."
        }
        if lower.contains("network") || lower.contains("offline") || lower.contains("connection") {
            return "You appear offline. Check your connection and try again."
        }
        return raw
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


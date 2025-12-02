import SwiftUI
import Combine

/// Shared ViewModel for authentication screens.
/// Handles validation, API calls, and state management for login/signup flows.
@MainActor
final class AuthViewModel: ObservableObject {
    // MARK: - Form Fields
    
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var name: String = ""
    @Published var username: String = ""
    
    // MARK: - State
    
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var successMessage: String?
    
    // MARK: - Dependencies
    
    private let supabaseManager = SupabaseManager.shared
    private let authFlowManager = AuthFlowManager.shared
    
    // MARK: - Validation
    
    var isEmailValid: Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let pattern = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
        return trimmed.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
    
    var isPasswordValid: Bool {
        password.count >= 6
    }
    
    var isNameValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var isUsernameValid: Bool {
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var canCreateAccount: Bool {
        isEmailValid && isPasswordValid && !isLoading
    }
    
    var canSignIn: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !password.isEmpty &&
        !isLoading
    }
    
    // MARK: - Actions
    
    /// Create a new account with email and password
    func createAccount() {
        guard canCreateAccount else {
            if !isEmailValid {
                errorMessage = "Please enter a valid email address."
            } else if !isPasswordValid {
                errorMessage = "Password must be at least 6 characters."
            }
            return
        }
        
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        isLoading = true
        errorMessage = nil
        
        supabaseManager.signUp(email: trimmedEmail, password: password) { [weak self] success, error in
            Task { @MainActor in
                self?.isLoading = false
                if !success {
                    self?.errorMessage = error ?? "Sign up failed. Please try again."
                }
                // AuthFlowManager handles navigation on success
            }
        }
    }
    
    /// Sign in with existing email and password
    func signIn() {
        guard canSignIn else {
            if email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                errorMessage = "Email is required."
            } else if password.isEmpty {
                errorMessage = "Password is required."
            }
            return
        }
        
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        isLoading = true
        errorMessage = nil
        
        supabaseManager.signIn(email: trimmedEmail, password: password) { [weak self] success, error in
            Task { @MainActor in
                self?.isLoading = false
                if !success {
                    self?.errorMessage = error ?? "Invalid email or password."
                }
            }
        }
    }
    
    /// Sign in/up with Apple
    func signInWithApple() {
        isLoading = true
        errorMessage = nil
        
        supabaseManager.signInWithApple { [weak self] success, error in
            Task { @MainActor in
                self?.isLoading = false
                if !success {
                    self?.errorMessage = error ?? "Unable to sign in with Apple. Please try again."
                }
            }
        }
    }
    
    /// Send password reset email
    func sendPasswordReset() {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Please enter your email address."
            return
        }
        
        isLoading = true
        errorMessage = nil
        successMessage = nil
        
        supabaseManager.sendPasswordReset(email: trimmed) { [weak self] success, error in
            Task { @MainActor in
                self?.isLoading = false
                if success {
                    self?.successMessage = "Check your email for a reset link."
                } else {
                    self?.errorMessage = error ?? "Failed to send reset email."
                }
            }
        }
    }
    
    /// Submit display name and proceed to username step
    func submitName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Please enter your name."
            return
        }
        errorMessage = nil
        authFlowManager.progressToUsername(displayName: trimmed)
    }
    
    /// Create user profile with username
    func createProfile(displayName: String) {
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedUsername.isEmpty else {
            errorMessage = "Please enter a username."
            return
        }
        
        isLoading = true
        errorMessage = nil
        hideKeyboard()
        
        supabaseManager.createUserProfile(username: trimmedUsername, displayName: displayName) { [weak self] success, error in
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
        name = ""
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
}


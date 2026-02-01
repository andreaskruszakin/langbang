import Foundation

// MARK: - Constants

/// Internal constants for the Auth feature.
enum AuthConstants {
    /// Referral link base URL
    static let referralBaseURL = "https://applink.tunnelvision.so/invite-friend?referralCode=PUMEA"
    
    /// Default username prefix for new users
    static let defaultUsernamePrefix = "Visionary"
    
    /// Minimum password length
    static let minPasswordLength = 6
}

// MARK: - Validator

/// Pure logic for validating authentication inputs.
struct AuthValidator {
    /// Validates email format using standard regex
    static func isEmailValid(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let pattern = #"^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$"#
        return trimmed.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
    
    /// Validates password strength (minimum length)
    static func isPasswordValid(_ password: String) -> Bool {
        password.count >= AuthConstants.minPasswordLength
    }
    
    /// Validates username format
    static func isUsernameValid(_ username: String) -> Bool {
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
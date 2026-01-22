import Foundation

/// Typed authentication errors for the application.
/// Maps low-level Supabase/Network errors to domain-specific failures.
public enum AuthError: LocalizedError, Equatable {
    case invalidCredentials
    case emailNotConfirmed
    case emailAlreadyInUse
    case rateLimitExceeded
    case networkError
    case canceled
    case sessionExpired
    case unknown(String)
    
    public var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return "Invalid email or password."
        case .emailNotConfirmed:
            return "Please confirm your email before signing in."
        case .emailAlreadyInUse:
            return "An account with this email already exists."
        case .rateLimitExceeded:
            return "Too many attempts. Please try again later."
        case .networkError:
            return "Network connection lost. Please check your internet."
        case .canceled:
            return "The operation was canceled."
        case .sessionExpired:
            return "Your session has expired. Please sign in again."
        case .unknown(let message):
            return message
        }
    }
    
    /// Maps any Error to a domain-specific AuthError
    public static func map(_ error: Error) -> AuthError {
        if let authError = error as? AuthError {
            return authError
        }
        
        if let appleError = error as? AppleSignInError {
            switch appleError {
            case .canceled:
                return .canceled
            case .invalidCredential, .invalidIdentityToken, .custom:
                return .unknown(appleError.localizedDescription)
            }
        }

        let nsError = error as NSError
        
        // Handle Network Errors
        if nsError.domain == NSURLErrorDomain {
            return .networkError
        }

        // Handle Apple Sign In Cancellation
        if nsError.domain == "com.apple.AuthenticationServices.AuthorizationError" {
            if nsError.code == 1 { // ASAuthorizationError.canceled
                return .canceled
            }
        }

        let message = error.localizedDescription.lowercased()
        
        if message.contains("jwt expired") || message.contains("session expired") || message.contains("invalid_grant") {
            return .sessionExpired
        }
        
        // Fallback to string matching for Supabase specific messages if they don't provide codes
        if message.contains("invalid login") || message.contains("invalid credentials") {
            return .invalidCredentials
        }
        if message.contains("not confirmed") {
            return .emailNotConfirmed
        }
        if message.contains("already registered") || message.contains("already exists") {
            return .emailAlreadyInUse
        }
        if message.contains("rate limit") {
            return .rateLimitExceeded
        }
        
        return .unknown(error.localizedDescription)
    }
}

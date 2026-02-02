import Foundation

/// Unified error type for Core services and repositories.
public enum DomainError: LocalizedError, Equatable {
    case notAuthenticated
    case invalidPayload
    case notFound
    case conflict
    case networkError
    case canceled
    case sessionExpired
    case invalidCredentials
    case emailNotConfirmed
    case emailAlreadyInUse
    case rateLimitExceeded
    case backend(String)
    case unknown(String)
    
    public var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You are not signed in. Please sign in to continue."
        case .invalidPayload:
            return "The data provided was invalid."
        case .notFound:
            return "The requested item was not found."
        case .conflict:
            return "A conflict occurred with the existing data."
        case .networkError:
            return "Network connection lost. Please check your internet."
        case .canceled:
            return "The operation was canceled."
        case .sessionExpired:
            return "Your session has expired. Please sign in again."
        case .invalidCredentials:
            return "Invalid email or password."
        case .emailNotConfirmed:
            return "Please confirm your email before signing in."
        case .emailAlreadyInUse:
            return "An account with this email already exists."
        case .rateLimitExceeded:
            return "Too many attempts. Please try again later."
        case .backend(let message), .unknown(let message):
            return message
        }
    }
}

// MARK: - Error Mapping

public extension Error {
    /// Maps any Error to a domain-specific DomainError
    var asDomainError: DomainError {
        if let domainError = self as? DomainError {
            return domainError
        }
        
        let errorString = "\(self)"
        
        // Handle specific platform errors (Apple Sign In, etc.)
        if errorString.contains("ASAuthorizationError") && errorString.contains("code 1") {
            return .canceled
        }
        
        // Handle Network Errors
        let nsError = self as NSError
        if nsError.domain == NSURLErrorDomain {
            return .networkError
        }

        // Handle common Supabase/Database error patterns
        let message = errorString.lowercased()
        
        if message.contains("jwt expired") || message.contains("session expired") || message.contains("invalid_grant") {
            return .sessionExpired
        }
        
        if message.contains("404") || message.contains("not found") {
            return .notFound
        }
        
        if message.contains("409") || message.contains("duplicate") || message.contains("already exists") {
            return .conflict
        }
        
        if message.contains("401") || message.contains("not authenticated") {
            return .notAuthenticated
        }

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
        
        if message.contains("json") || message.contains("decoding") || message.contains("invalid payload") {
            return .invalidPayload
        }
        
        return .unknown(self.localizedDescription)
    }
}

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

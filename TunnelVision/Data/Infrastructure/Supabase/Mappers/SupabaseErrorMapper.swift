import Foundation
import Auth

// MARK: - Error Mapping

public extension Error {
    /// Maps any Error to a domain-specific DomainError.
    /// 
    /// This mapper lives in the Data layer because it contains knowledge of 
    /// specific backend error strings and platform-specific error codes.
    var asDomainError: DomainError {
        if let domainError = self as? DomainError {
            return domainError
        }

        if let authError = self as? AuthError {
            switch authError {
            case .sessionMissing:
                return .sessionExpired
            case .api(let apiMessage, let errorCode, _, _):
                let lowercasedMessage = apiMessage.lowercased()

                switch errorCode {
                case .sessionExpired, .sessionNotFound, .refreshTokenNotFound, .refreshTokenAlreadyUsed:
                    return .sessionExpired
                case .invalidCredentials:
                    return .invalidCredentials
                case .emailNotConfirmed, .phoneNotConfirmed:
                    return .emailNotConfirmed
                case .emailExists, .userAlreadyExists:
                    return .emailAlreadyInUse
                case .overRequestRateLimit, .overEmailSendRateLimit, .overSMSSendRateLimit:
                    return .rateLimitExceeded
                case .providerDisabled, .oauthProviderNotSupported:
                    return .backend("Sign in with Apple is not enabled right now. Please try again later.")
                case .unexpectedAudience:
                    return .backend("Sign in with Apple is currently unavailable. Please try again.")
                case .validationFailed:
                    if lowercasedMessage.contains("nonce") {
                        return .backend("Sign in with Apple couldn't be verified. Please try again.")
                    }
                    if lowercasedMessage.contains("issuer")
                        || lowercasedMessage.contains("id token")
                        || lowercasedMessage.contains("id_token") {
                        return .backend("Sign in with Apple is currently unavailable. Please try again.")
                    }
                case .unexpectedFailure:
                    return .backend("Sign in is temporarily unavailable. Please try again.")
                default:
                    break
                }
            default:
                break
            }
        }

        if self is CancellationError {
            return .canceled
        }
        
        let errorString = "\(self)"
        
        // Handle specific platform errors (Apple Sign In, etc.)
        if errorString.contains("ASAuthorizationError") && errorString.contains("code 1") {
            return .canceled
        }
        
        // Handle Network Errors
        let nsError = self as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorCancelled:
                return .canceled
            case NSURLErrorNotConnectedToInternet,
                 NSURLErrorNetworkConnectionLost,
                 NSURLErrorTimedOut,
                 NSURLErrorCannotFindHost,
                 NSURLErrorCannotConnectToHost,
                 NSURLErrorDNSLookupFailed,
                 NSURLErrorInternationalRoamingOff,
                 NSURLErrorDataNotAllowed,
                 NSURLErrorSecureConnectionFailed:
                return .networkError
            default:
                return .unknown(self.localizedDescription)
            }
        }

        // Handle common Supabase/Database error patterns
        let message = errorString.lowercased()
        
        if message.contains("jwt expired") || message.contains("session expired") || message.contains("invalid_grant") {
            return .sessionExpired
        }

        if message.contains("user_profiles_auth_fk")
            || (message.contains("user_profiles") && message.contains("violates foreign key constraint")) {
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

        if message.contains("provider is not enabled") || message.contains("unsupported provider") {
            return .backend("Sign in with Apple is not enabled right now. Please try again later.")
        }

        if message.contains("nonce") {
            return .backend("Sign in with Apple couldn't be verified. Please try again.")
        }

        if message.contains("audience") || message.contains("id_token") {
            return .backend("Sign in with Apple is currently unavailable. Please try again.")
        }
        
        if message.contains("json") || message.contains("decoding") || message.contains("invalid payload") {
            return .invalidPayload
        }
        
        return .unknown(self.localizedDescription)
    }
}

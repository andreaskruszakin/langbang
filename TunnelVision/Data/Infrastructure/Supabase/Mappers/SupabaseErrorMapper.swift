import Foundation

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

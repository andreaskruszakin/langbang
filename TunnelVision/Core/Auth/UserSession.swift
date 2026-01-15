import Foundation

/// A thread-safe, immutable representation of the current user's identity.
/// Suitable for passing to background services.
public struct UserSession: Sendable, Equatable {
    public let userId: UUID
    public let email: String?
    
    public init(userId: UUID, email: String?) {
        self.userId = userId
        self.email = email
    }
}

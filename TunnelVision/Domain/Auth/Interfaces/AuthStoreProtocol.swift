import Foundation
import Combine

/// A thread-safe, immutable representation of the current user's identity.
public struct UserSession: Sendable, Equatable {
    public let userId: UUID
    public let email: String?
    
    public init(userId: UUID, email: String?) {
        self.userId = userId
        self.email = email
    }
}

/// Protocol for objects that can provide the current user session.
public protocol AuthSessionProviding: Sendable {
    func getCurrentSession() -> UserSession?
}

/// Read-only interface for authentication state.
@MainActor
public protocol AuthStoreProtocol {
    var isAuthenticated: Bool { get }
    var userProfile: AppUser? { get }
    var isLoading: Bool { get }
    var error: String? { get }
    var lastCoreError: CoreError? { get }
    var isInitialized: Bool { get }
}

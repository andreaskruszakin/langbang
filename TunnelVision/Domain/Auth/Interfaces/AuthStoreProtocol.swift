import Foundation
import Combine
import Auth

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
public protocol AuthStoreProtocol: AuthSessionProviding, Sendable {
    @MainActor var isAuthenticated: Bool { get }
    @MainActor var userProfile: AppUser? { get }
    @MainActor var currentUser: User? { get }
    @MainActor var session: UserSession? { get }
    @MainActor var isLoading: Bool { get }
    @MainActor var error: String? { get }
    @MainActor var lastCoreError: CoreError? { get }
    @MainActor var isInitialized: Bool { get }
}

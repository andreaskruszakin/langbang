import Foundation

/// A thread-safe, immutable snapshot of the entire authentication state.
/// Useful for capturing state on the MainActor and passing it to background tasks.
public struct AuthSnapshot: Sendable, Equatable {
    public let isAuthenticated: Bool
    public let userId: UUID?
    public let profile: UserProfile?
    public let isLoading: Bool
    public let isInitialized: Bool
    public let error: String?
    
    public init(
        isAuthenticated: Bool,
        userId: UUID?,
        profile: UserProfile?,
        isLoading: Bool,
        isInitialized: Bool,
        error: String?
    ) {
        self.isAuthenticated = isAuthenticated
        self.userId = userId
        self.profile = profile
        self.isLoading = isLoading
        self.isInitialized = isInitialized
        self.error = error
    }
}

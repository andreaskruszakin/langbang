import Foundation
import Auth
import Observation

#if DEBUG
/// Mock implementation of AuthStore for SwiftUI Previews and testing.
@MainActor
@Observable
public final class MockAuthStore: AuthStoreProtocol {
    public var isAuthenticated: Bool
    public var currentUser: User?
    public var userProfile: AppUser?
    public var isLoading: Bool
    public var error: String?
    public var isInitialized: Bool
    
    public init(
        isAuthenticated: Bool = false,
        currentUser: User? = nil,
        userProfile: AppUser? = nil,
        isLoading: Bool = false,
        error: String? = nil,
        isInitialized: Bool = true
    ) {
        self.isAuthenticated = isAuthenticated
        self.currentUser = currentUser
        self.userProfile = userProfile
        self.isLoading = isLoading
        self.error = error
        self.isInitialized = isInitialized
    }
    
    /// Pre-configured mock for an authenticated user with a complete profile.
    public static var authenticated: MockAuthStore {
        MockAuthStore(
            isAuthenticated: true,
            userProfile: AppUser(
                id: UUID(),
                username: "mock_user",
                displayName: "Mock User",
                email: "mock@example.com",
                phoneNumber: nil,
                profileImageUrl: "https://example.com/avatar.jpg",
                createdAt: Date(),
                updatedAt: Date(),
                isPremium: true,
                showHabitsOnPublicProfile: true,
                stats: UserStats(activeVisions: 3, identities: 2)
            ),
            isInitialized: true
        )
    }
    
    /// Pre-configured mock for a new user without a profile yet.
    public static var authenticatedNoProfile: MockAuthStore {
        MockAuthStore(
            isAuthenticated: true,
            userProfile: nil,
            isInitialized: true
        )
    }
    
    /// Pre-configured mock for an unauthenticated user.
    public static var unauthenticated: MockAuthStore {
        MockAuthStore(isAuthenticated: false, isInitialized: true)
    }
    
    /// Pre-configured mock for the loading/bootstrapping state.
    public static var loading: MockAuthStore {
        MockAuthStore(isLoading: true, isInitialized: false)
    }
    
    /// Helper to update state in tests/previews
    public func update(
        isAuthenticated: Bool? = nil,
        isLoading: Bool? = nil,
        error: String? = nil
    ) {
        if let isAuthenticated = isAuthenticated { self.isAuthenticated = isAuthenticated }
        if let isLoading = isLoading { self.isLoading = isLoading }
        if let error = error { self.error = error }
    }
}
#endif

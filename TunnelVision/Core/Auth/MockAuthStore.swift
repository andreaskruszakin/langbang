import Foundation
import Auth

#if DEBUG
/// Mock implementation of AuthStore for SwiftUI Previews and testing.
@MainActor
public final class MockAuthStore: ObservableObject, AuthStoreProtocol {
    @Published public var isAuthenticated: Bool
    @Published public var currentUser: User?
    @Published public var userProfile: UserProfile?
    @Published public var isLoading: Bool
    @Published public var error: String?
    @Published public var isInitialized: Bool
    
    public init(
        isAuthenticated: Bool = false,
        currentUser: User? = nil,
        userProfile: UserProfile? = nil,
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
            userProfile: UserProfile(
                id: "mock-user-id",
                username: "mock_user",
                profileImageUrl: "https://example.com/avatar.jpg",
                createdAt: Date(),
                stats: UserStats(activeVisions: 3, identities: 2),
                showHabitsOnPublicProfile: true,
                isPremium: true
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

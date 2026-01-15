import Foundation
import Auth
import Combine

/// Single source of truth for authentication state.
/// Managed by AuthSessionManager and ProfileManager.
@MainActor
public final class AuthStore: ObservableObject, AuthStoreProtocol, AuthSessionProviding {
    
    // MARK: - Singleton
    
    public static let shared = AuthStore()
    
    // MARK: - Published State
    
    @Published public internal(set) var isAuthenticated = false
    @Published public internal(set) var currentUser: User?
    @Published public internal(set) var userProfile: UserProfile?
    @Published public internal(set) var isLoading = true
    @Published public internal(set) var error: String?
    @Published public internal(set) var isInitialized = false
    
    // MARK: - Init
    
    public init() {}
    
    // MARK: - Identity & Snapshotting
    
    /// Returns an immutable representation of the current session, if one exists.
    public var session: UserSession? {
        guard let user = currentUser else { return nil }
        return UserSession(userId: user.id, email: user.email)
    }
    
    /// Conformance to AuthSessionProviding
    public nonisolated func getCurrentSession() -> UserSession? {
        lock.lock()
        defer { lock.unlock() }
        return _currentSession
    }

    private let lock = NSRecursiveLock()
    private nonisolated(unsafe) var _currentSession: UserSession?
    
    /// Captures a thread-safe snapshot of the current authentication state.
    public func snapshot() -> AuthSnapshot {
        AuthSnapshot(
            isAuthenticated: isAuthenticated,
            userId: currentUser?.id,
            profile: userProfile,
            isLoading: isLoading,
            isInitialized: isInitialized,
            error: error
        )
    }
    
    // MARK: - Internal Update Methods
    
    /// Updates multiple properties at once to minimize UI refreshes.
    func update(
        isAuthenticated: Bool? = nil,
        user: User? = nil,
        profile: UserProfile? = nil,
        isLoading: Bool? = nil,
        isInitialized: Bool? = nil,
        error: String? = nil
    ) {
        if let isAuthenticated = isAuthenticated { self.isAuthenticated = isAuthenticated }
        if let user = user { 
            self.currentUser = user 
            lock.lock()
            self._currentSession = UserSession(userId: user.id, email: user.email)
            lock.unlock()
        }
        if let profile = profile { self.userProfile = profile }
        if let isLoading = isLoading { self.isLoading = isLoading }
        if let isInitialized = isInitialized { self.isInitialized = isInitialized }
        if let error = error { self.error = error }
    }
    
    /// Resets state (e.g., on sign out).
    func reset() {
        isAuthenticated = false
        currentUser = nil
        lock.lock()
        _currentSession = nil
        lock.unlock()
        userProfile = nil
        isLoading = false
        isInitialized = true
        error = nil
    }
}


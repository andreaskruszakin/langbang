import Foundation
import Combine
import Auth
import Observation

/// Single source of truth for authentication state.
@MainActor
@Observable
public final class AuthStore: AuthStoreProtocol, AuthSessionProviding {
    
    public struct State: Equatable {
        public var isAuthenticated = false
        public var currentUser: User?
        public var userProfile: AppUser?
        public var isLoading = true
        public var error: String?
        public var lastAuthError: AuthError?
        public var isInitialized = false

        public static func == (lhs: State, rhs: State) -> Bool {
            lhs.isAuthenticated == rhs.isAuthenticated &&
            lhs.currentUser?.id == rhs.currentUser?.id &&
            lhs.userProfile == rhs.userProfile &&
            lhs.isLoading == rhs.isLoading &&
            lhs.error == rhs.error &&
            lhs.lastAuthError == rhs.lastAuthError &&
            lhs.isInitialized == rhs.isInitialized
        }
    }
    
    // MARK: - Singleton
    
    public static let shared = AuthStore()
    
    // MARK: - State

    public private(set) var state = State()
    
    // MARK: - AuthStoreProtocol Accessors
    
    public var isAuthenticated: Bool { state.isAuthenticated }
    public var currentUser: User? { state.currentUser }
    public var userProfile: AppUser? { state.userProfile }
    public var isLoading: Bool { state.isLoading }
    public var error: String? { state.error }
    public var lastAuthError: AuthError? { state.lastAuthError }
    public var isInitialized: Bool { state.isInitialized }
    
    // MARK: - Events
    
    /// Published when a new user session starts.
    public let sessionStarted = PassthroughSubject<UUID, Never>()
    
    // MARK: - Init
    
    public init() {}
    
    // MARK: - Identity
    
    public var session: UserSession? {
        guard let user = currentUser else { return nil }
        return UserSession(userId: user.id, email: user.email)
    }
    
    public nonisolated func getCurrentSession() -> UserSession? {
        return sessionLock.withLock { _currentSession }
    }

    private let sessionLock = NSLock()
    @ObservationIgnored private nonisolated(unsafe) var _currentSession: UserSession?
    
    // MARK: - Internal Update Methods
    
    /// Updates state atomically.
    func update(
        isAuthenticated: Bool? = nil,
        user: User? = nil,
        profile: AppUser? = nil,
        isLoading: Bool? = nil,
        isInitialized: Bool? = nil,
        error: String? = nil,
        authError: AuthError? = nil,
        clearUser: Bool = false,
        clearProfile: Bool = false
    ) {
        var next = state
        
        if let isAuthenticated = isAuthenticated { next.isAuthenticated = isAuthenticated }
        
        if clearUser {
            next.currentUser = nil
            sessionLock.withLock { self._currentSession = nil }
        } else if let user = user { 
            next.currentUser = user 
            sessionLock.withLock {
                self._currentSession = UserSession(userId: user.id, email: user.email)
            }
        }
        
        if clearProfile {
            next.userProfile = nil
        } else if let profile = profile {
            next.userProfile = profile
        }
        
        if let isLoading = isLoading { next.isLoading = isLoading }
        if let isInitialized = isInitialized { next.isInitialized = isInitialized }
        
        if let error = error { 
            next.error = error 
        } else if isAuthenticated == true || user != nil {
            next.error = nil
        }
        
        if let authError = authError { next.lastAuthError = authError }
        
        if next != state {
            state = next
        }
    }
    
    /// Resets state (e.g., on sign out).
    func reset() {
        sessionLock.withLock { _currentSession = nil }
        var newState = State()
        newState.isLoading = false
        newState.isInitialized = true
        state = newState
    }
}

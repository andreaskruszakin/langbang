import Foundation
import Combine
import Auth

/// Single source of truth for authentication state.
@MainActor
public final class AuthStore: ObservableObject, AuthStoreProtocol, AuthSessionProviding {
    
    public struct State: Equatable {
        public var isAuthenticated = false
        public var currentUser: User?
        public var userProfile: UserProfile?
        public var isLoading = true
        public var error: String?
        public var lastAuthError: AuthError?
        public var isInitialized = false
    }
    
    // MARK: - Singleton
    
    public static let shared = AuthStore()
    
    // MARK: - Published State
    
    @Published public private(set) var state = State()
    
    // MARK: - Projected Publishers for UI
    
    /// Publisher for authentication state changes (projected from atomic state)
    public var isAuthenticatedPublisher: AnyPublisher<Bool, Never> {
        $state.map(\.isAuthenticated).removeDuplicates().eraseToAnyPublisher()
    }
    
    /// Publisher for initialization state changes (projected from atomic state)
    public var isInitializedPublisher: AnyPublisher<Bool, Never> {
        $state.map(\.isInitialized).removeDuplicates().eraseToAnyPublisher()
    }
    
    // MARK: - AuthStoreProtocol Accessors
    
    public var isAuthenticated: Bool { state.isAuthenticated }
    public var currentUser: User? { state.currentUser }
    public var userProfile: UserProfile? { state.userProfile }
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
    private nonisolated(unsafe) var _currentSession: UserSession?
    
    // MARK: - Internal Update Methods
    
    /// Updates state atomically.
    func update(
        isAuthenticated: Bool? = nil,
        user: User? = nil,
        profile: UserProfile? = nil,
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
        state = State(isLoading: false, isInitialized: true)
    }
}


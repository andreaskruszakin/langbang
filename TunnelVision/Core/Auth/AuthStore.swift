import Foundation
import Combine
import Auth
import Observation

/// Read-only interface for authentication state.
/// ViewModels should depend on this protocol rather than the concrete store.
@MainActor
public protocol AuthStoreProtocol {
    /// True if the user has an active session.
    var isAuthenticated: Bool { get }
    
    /// The low-level Supabase User object.
    var currentUser: User? { get }
    
    /// The application-specific user profile.
    var userProfile: AppUser? { get }
    
    /// True if an authentication or profile operation is in progress.
    var isLoading: Bool { get }
    
    /// The last error message, if any.
    var error: String? { get }
    
    /// True if the initial session check has completed.
    var isInitialized: Bool { get }
}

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

/// Protocol for objects that can provide the current user session.
/// Designed to be Sendable so it can be passed to background services.
public protocol AuthSessionProviding: Sendable {
    /// Returns the current user session, if one exists.
    func getCurrentSession() -> UserSession?
}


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
    
    func startLoading() {
        state.isLoading = true
        state.error = nil
    }

    func stopLoading() {
        state.isLoading = false
    }

    func setError(_ message: String) {
        state.error = message
        state.isLoading = false
    }
    
    func setAuthError(_ error: AuthError) {
        state.lastAuthError = error
        state.error = error.localizedDescription
        state.isLoading = false
    }

    func setAuthenticated(user: User) {
        let isNewUser = state.currentUser?.id != user.id
        
        // If user changed, clear old profile
        if isNewUser {
            state.userProfile = nil
        }
        
        state.isAuthenticated = true
        state.currentUser = user
        state.error = nil
        state.isLoading = false
        state.isInitialized = true
        
        sessionLock.withLock {
            self._currentSession = UserSession(userId: user.id, email: user.email)
        }
        
        if isNewUser {
            sessionStarted.send(user.id)
        }
    }
    
    func setProfile(_ profile: AppUser) {
        state.userProfile = profile
    }
    
    func markInitialized() {
        state.isInitialized = true
        state.isLoading = false
    }
    
    /// Resets state (e.g., on sign out).
    func signOut() {
        sessionLock.withLock { _currentSession = nil }
        var newState = State()
        newState.isLoading = false
        newState.isInitialized = true
        state = newState
    }
}
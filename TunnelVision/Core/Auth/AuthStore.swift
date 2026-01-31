import Foundation
import Combine
import Auth
import Observation

// MARK: - Protocols

/// Read-only interface for authentication state.
@MainActor
public protocol AuthStoreProtocol {
    var isAuthenticated: Bool { get }
    var currentUser: User? { get }
    var userProfile: AppUser? { get }
    var isLoading: Bool { get }
    var error: String? { get }
    var lastCoreError: CoreError? { get }
    var isInitialized: Bool { get }
}

// MARK: - Models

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

// MARK: - AuthStore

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
        public var lastCoreError: CoreError?
        public var isInitialized = false

        public static func == (lhs: State, rhs: State) -> Bool {
            lhs.isAuthenticated == rhs.isAuthenticated &&
            lhs.currentUser?.id == rhs.currentUser?.id &&
            lhs.userProfile == rhs.userProfile &&
            lhs.isLoading == rhs.isLoading &&
            lhs.error == rhs.error &&
            lhs.lastCoreError == rhs.lastCoreError &&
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
    public var lastCoreError: CoreError? { state.lastCoreError }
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
    
    func setCoreError(_ error: CoreError) {
        state.lastCoreError = error
        state.error = error.localizedDescription
        state.isLoading = false
    }

    func setAuthenticated(user: User) {
        let isNewUser = state.currentUser?.id != user.id
        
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
    
    func signOut() {
        sessionLock.withLock { _currentSession = nil }
        var newState = State()
        newState.isLoading = false
        newState.isInitialized = true
        state = newState
    }
}

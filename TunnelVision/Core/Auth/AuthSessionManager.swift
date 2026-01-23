import Foundation
import Supabase
import Auth

/// Owns auth/session flows while syncing state back to AuthStore.
@MainActor
final class AuthSessionManager: AuthSignOutProviding {
    private let client: SupabaseClient
    private let store: AuthStore
    private let profileService: ProfileService
    private let appleSignInService: AppleSignInProviding

    private var isListening = false
    private var bootstrapContinuation: CheckedContinuation<Void, Never>?
    
    // MARK: - Persistence Constants
    
    private enum Keys {
        static let wasAuthenticated = "AuthSessionManager.wasAuthenticated"
        static let lastUserId = "AuthSessionManager.lastUserId"
    }
    
    private func markAuthenticated(userId: String) {
        UserDefaults.standard.set(true, forKey: Keys.wasAuthenticated)
        UserDefaults.standard.set(userId, forKey: Keys.lastUserId)
    }
    
    private func clearAuthenticatedFlag() {
        UserDefaults.standard.removeObject(forKey: Keys.wasAuthenticated)
        UserDefaults.standard.removeObject(forKey: Keys.lastUserId)
    }
    
    nonisolated static func lastAuthenticatedUserId() -> UUID? {
        guard let raw = UserDefaults.standard.string(forKey: Keys.lastUserId),
              let id = UUID(uuidString: raw) else {
            return nil
        }
        return id
    }

    init(
        client: SupabaseClient,
        store: AuthStore,
        profileService: ProfileService,
        appleSignInService: AppleSignInProviding
    ) {
        self.client = client
        self.store = store
        self.profileService = profileService
        self.appleSignInService = appleSignInService
    }

    /// Triggers the session restoration process and waits for the initial state.
    func bootstrapSession() {
        // Start listener if not already running
        setupAuthStateListener()
        
        Task {
            // Give the listener a reasonable window to find a session
            // If it takes longer than 2s, we continue (likely offline or no session)
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            
            if store.isLoading {
                #if DEBUG
                print("⏱️ AuthSessionManager: Bootstrap window finished. Proceeding with current state.")
                #endif
                store.update(isLoading: false, isInitialized: true)
            }
        }
    }

    func setupAuthStateListener() {
        guard !isListening else { return }
        isListening = true
        
        Task {
            for await (event, session) in client.auth.authStateChanges {
                #if DEBUG
                print("🔐 [AuthSessionManager] Auth Event: \(event)")
                #endif
                
                switch event {
                case .initialSession:
                    if let session, session.isExpired {
                        clearSession()
                    } else if let user = session?.user {
                        applySession(user)
                        let profile = try? await profileService.fetchProfile(id: user.id)
                        applyProfile(profile)
                    } else {
                        clearSession()
                    }
                case .signedIn, .tokenRefreshed:
                    if let user = session?.user {
                        applySession(user)
                        let profile = try? await profileService.fetchProfile(id: user.id)
                        applyProfile(profile)
                    } else {
                        clearSession()
                    }
                case .signedOut, .userDeleted:
                    clearSession()
                default:
                    break
                }
                
                // Once we have processed the first event (initialSession or other), mark as initialized
                if store.isLoading {
                    store.update(isLoading: false, isInitialized: true)
                }
            }
        }
    }

    func refreshSession() async throws {
        guard store.isAuthenticated else { return }
        
        do {
            let session = try await client.auth.refreshSession()
            applySession(session.user)
            let profile = try? await profileService.fetchProfile(id: session.user.id)
            applyProfile(profile)
        } catch {
            let mapped = handleAuthError(error)
            if mapped != .networkError {
                clearSession()
                throw mapped
            }
        }
    }

    func sendPasswordReset(email: String) async throws {
        do {
            try await client.auth.resetPasswordForEmail(email, redirectTo: SupabaseConfig.resetPasswordRedirectURL)
        } catch {
            throw handleAuthError(error)
        }
    }

    func signInWithApple() async throws -> User {
        do {
            let credentials = try await appleSignInService.startSignIn()
            let session = try await client.auth.signInWithIdToken(
                credentials: .init(
                    provider: .apple,
                    idToken: credentials.idToken,
                    nonce: credentials.nonce
                )
            )
            applySession(session.user)
            let profile = try? await profileService.fetchProfile(id: session.user.id)
            applyProfile(profile)
            return session.user
        } catch {
            throw handleAuthError(error)
        }
    }

    func signUp(email: String, password: String) async throws -> User {
        do {
            _ = try await client.auth.signUp(email: email, password: password)

            if let existingSession = try? await client.auth.session {
                applySession(existingSession.user)
                let profile = try? await profileService.fetchProfile(id: existingSession.user.id)
                applyProfile(profile)
                return existingSession.user
            }
            
            let result = try await client.auth.signIn(email: email, password: password)
            applySession(result.user)
            let profile = try? await profileService.fetchProfile(id: result.user.id)
            applyProfile(profile)
            return result.user
        } catch {
            throw handleAuthError(error)
        }
    }

    func signIn(email: String, password: String) async throws -> User {
        do {
            let result = try await client.auth.signIn(email: email, password: password)
            applySession(result.user)
            let profile = try? await profileService.fetchProfile(id: result.user.id)
            applyProfile(profile)
            return result.user
        } catch {
            throw handleAuthError(error)
        }
    }

    func signOut() async throws {
        do {
            try await client.auth.signOut()
            clearSession()
        } catch {
            throw handleAuthError(error)
        }
    }
    
    @discardableResult
    func handleAuthURL(_ url: URL) async -> Bool {
        do {
            let session = try await client.auth.session(from: url)
            applySession(session.user)
            let profile = try? await profileService.fetchProfile(id: session.user.id)
            applyProfile(profile)
            return true
        } catch {
            return false
        }
    }
    
    func updatePassword(_ newPassword: String) async throws {
        do {
            try await client.auth.update(user: UserAttributes(password: newPassword))
        } catch {
            throw handleAuthError(error)
        }
    }

    private func handleAuthError(_ error: Error) -> AuthError {
        let mapped = AuthError.map(error)
        if mapped == .sessionExpired {
            store.update(authError: mapped)
        }
        return mapped
    }

    private func applySession(_ user: User) {
        let didChangeUser = store.currentUser?.id != user.id
        store.update(
            isAuthenticated: true,
            user: user,
            isLoading: false,
            isInitialized: true,
            clearProfile: didChangeUser
        )
        markAuthenticated(userId: user.id.uuidString)
        if didChangeUser {
            store.sessionStarted.send(user.id)
        }
    }

    private func applyProfile(_ profile: UserProfile?) {
        guard let profile else { return }
        store.update(profile: profile)
    }

    private func clearSession() {
        clearAuthenticatedFlag()
        store.update(
            isAuthenticated: false,
            user: nil,
            profile: nil,
            isLoading: false,
            isInitialized: true,
            clearUser: true,
            clearProfile: true
        )
    }

    /// Retries session refresh with a specific configuration.
    func refreshSessionWithRetry(retries: Int, delay: TimeInterval, completion: @escaping (Bool, String?) -> Void) {
        Task {
            var lastError: String?
            for _ in 0...retries {
                do {
                    try await refreshSession()
                    completion(true, nil)
                    return
                } catch {
                    lastError = error.localizedDescription
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
            completion(false, lastError)
        }
    }
}

extension Notification.Name {
    static let userSessionStarted = Notification.Name("userSessionStarted")
}

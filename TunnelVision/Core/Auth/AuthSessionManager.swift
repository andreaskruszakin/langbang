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
    
    private var wasAuthenticated: Bool {
        UserDefaults.standard.bool(forKey: Keys.wasAuthenticated)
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
                        clearAuthenticatedFlag()
                        await updateAuthState(user: nil, profile: nil)
                    } else if let user = session?.user {
                        markAuthenticated(userId: user.id.uuidString)
                        let profile = try? await profileService.fetchProfile(id: user.id)
                        await updateAuthState(user: user, profile: profile)
                    } else {
                        if wasAuthenticated {
                            clearAuthenticatedFlag()
                        }
                        await updateAuthState(user: nil, profile: nil)
                    }
                case .signedIn, .tokenRefreshed:
                    if let user = session?.user {
                        markAuthenticated(userId: user.id.uuidString)
                        let profile = try? await profileService.fetchProfile(id: user.id)
                        await updateAuthState(user: user, profile: profile)
                    } else {
                        await updateAuthState(user: nil, profile: nil)
                    }
                case .signedOut, .userDeleted:
                    clearAuthenticatedFlag()
                    await updateAuthState(user: nil, profile: nil)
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
            let profile = try? await profileService.fetchProfile(id: session.user.id)
            await updateAuthState(user: session.user, profile: profile)
        } catch {
            let mapped = handleAuthError(error)
            if mapped != .networkError {
                clearAuthenticatedFlag()
                await updateAuthState(user: nil, profile: nil)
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
            let profile = try? await profileService.fetchProfile(id: session.user.id)
            await updateAuthState(user: session.user, profile: profile)
            return session.user
        } catch {
            throw handleAuthError(error)
        }
    }

    func signUp(email: String, password: String) async throws -> User {
        do {
            _ = try await client.auth.signUp(email: email, password: password)

            if let existingSession = try? await client.auth.session {
                let profile = try? await profileService.fetchProfile(id: existingSession.user.id)
                await updateAuthState(user: existingSession.user, profile: profile)
                return existingSession.user
            }
            
            let result = try await client.auth.signIn(email: email, password: password)
            let profile = try? await profileService.fetchProfile(id: result.user.id)
            await updateAuthState(user: result.user, profile: profile)
            return result.user
        } catch {
            throw handleAuthError(error)
        }
    }

    func signIn(email: String, password: String) async throws -> User {
        do {
            let result = try await client.auth.signIn(email: email, password: password)
            let profile = try? await profileService.fetchProfile(id: result.user.id)
            await updateAuthState(user: result.user, profile: profile)
            return result.user
        } catch {
            throw handleAuthError(error)
        }
    }

    func signOut() async throws {
        do {
            try await client.auth.signOut()
            clearAuthenticatedFlag()
            await updateAuthState(user: nil, profile: nil)
        } catch {
            throw handleAuthError(error)
        }
    }
    
    @discardableResult
    func handleAuthURL(_ url: URL) async -> Bool {
        do {
            let session = try await client.auth.session(from: url)
            let profile = try? await profileService.fetchProfile(id: session.user.id)
            await updateAuthState(user: session.user, profile: profile)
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

    @MainActor
    private func updateAuthState(user: User?, profile: UserProfile?) async {
        store.update(
            isAuthenticated: user != nil,
            user: user,
            profile: profile,
            isLoading: false,
            isInitialized: true,
            clearUser: user == nil,
            clearProfile: user == nil
        )

        if let user {
            markAuthenticated(userId: user.id.uuidString)
            store.sessionStarted.send(user.id)
        }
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

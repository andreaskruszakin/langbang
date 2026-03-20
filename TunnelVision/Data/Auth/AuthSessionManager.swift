import Foundation
import Supabase
import Auth

/// Owns auth/session flows while syncing state back to AuthStore.
@MainActor
final class AuthSessionManager: AuthManagerProtocol {
    private let client: SupabaseClient
    private let store: AuthStore
    private let profileService: ProfileService
    private let appleSignInService: AppleSignInProviding
    private let config: AppConfigProtocol

    private var isListening = false
    private var bootstrapContinuation: CheckedContinuation<Void, Never>?
    
    private struct DeleteAccountErrorResponse: Decodable {
        let success: Bool?
        let message: String?
        let error: String?
    }
    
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
        appleSignInService: AppleSignInProviding,
        config: AppConfigProtocol
    ) {
        self.client = client
        self.store = store
        self.profileService = profileService
        self.appleSignInService = appleSignInService
        self.config = config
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
                store.markInitialized()
            }
        }
    }

    func setupAuthStateListener() {
        guard !isListening else { return }
        isListening = true
        
        Task {
            for await (event, session) in client.auth.authStateChanges {
                switch event {
                case .initialSession:
                    if let session, session.isExpired {
                        clearSession()
                    } else if let user = session?.user {
                        // Surface the cached session immediately so cold launch doesn't
                        // route through onboarding/login while remote validation is in flight.
                        applySession(user)

                        let isSessionStillValid = await validateInitialSession(session)
                        guard isSessionStillValid else {
                            continue
                        }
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
                    store.markInitialized()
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
            let mapped = handleDomainError(error)
            if mapped != .networkError {
                clearSession()
                throw mapped
            }
        }
    }

    func sendPasswordReset(email: String) async throws {
        do {
            try await client.auth.resetPasswordForEmail(email, redirectTo: config.resetPasswordRedirectURL)
        } catch {
            throw handleDomainError(error)
        }
    }

    func signInWithApple() async throws {
        do {
            let credentials = try await appleSignInService.startSignIn()
            let session = try await signInWithAppleSession(credentials: credentials)
            applySession(session.user)

            if let metadata = metadataFromAppleName(credentials.userName) {
                _ = try? await client.auth.update(user: UserAttributes(data: metadata))
            }

            let profile = try? await profileService.fetchProfile(id: session.user.id)
            applyProfile(profile)
        } catch {
            throw handleDomainError(error)
        }
    }

    func signUp(email: String, password: String) async throws {
        do {
            _ = try await client.auth.signUp(email: email, password: password)

            if let existingSession = try? await client.auth.session {
                applySession(existingSession.user)
                let profile = try? await profileService.fetchProfile(id: existingSession.user.id)
                applyProfile(profile)
                return
            }
            
            let result = try await client.auth.signIn(email: email, password: password)
            applySession(result.user)
            let profile = try? await profileService.fetchProfile(id: result.user.id)
            applyProfile(profile)
        } catch {
            throw handleDomainError(error)
        }
    }

    func signIn(email: String, password: String) async throws {
        do {
            let result = try await client.auth.signIn(email: email, password: password)
            applySession(result.user)
            let profile = try? await profileService.fetchProfile(id: result.user.id)
            applyProfile(profile)
        } catch {
            throw handleDomainError(error)
        }
    }

    func signOut() async throws {
        do {
            try await client.auth.signOut()
            clearSession()
        } catch {
            let mapped = handleDomainError(error)
            if mapped == .sessionExpired || mapped == .notAuthenticated {
                clearSession()
                return
            }
            throw mapped
        }
    }
    
    func deleteAccount() async throws {
        do {
            try await client.functions.invoke(
                "deleteAccount",
                options: FunctionInvokeOptions(method: .delete)
            )
            try? await client.auth.signOut()
            clearSession()
        } catch FunctionsError.httpError(let statusCode, let data) {
            if statusCode == 401 || statusCode == 403 || statusCode == 404 {
                clearSession()
                throw DomainError.sessionExpired
            }
            if let payload = try? JSONDecoder().decode(DeleteAccountErrorResponse.self, from: data) {
                throw DomainError.backend(
                    payload.error ?? payload.message ?? "Account deletion failed"
                )
            }
            throw DomainError.backend("Account deletion failed")
        } catch {
            let mapped = handleDomainError(error)
            if mapped == .sessionExpired || mapped == .notAuthenticated {
                clearSession()
            }
            throw mapped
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
            throw handleDomainError(error)
        }
    }

    private func handleDomainError(_ error: Error) -> DomainError {
        let mapped = error.asDomainError
        if mapped == .sessionExpired {
            store.setDomainError(mapped)
        }
        return mapped
    }

    private func applySession(_ user: User) {
        store.setAuthenticated(user: user)
        markAuthenticated(userId: user.id.uuidString)
    }

    private func applyProfile(_ profile: AppUser?) {
        guard let profile else { return }
        store.setProfile(profile)
    }

    private func clearSession() {
        clearAuthenticatedFlag()
        store.signOut()
    }

    private func validateInitialSession(_ session: Session?) async -> Bool {
        guard session != nil else { return false }

        do {
            // Force one server validation on cold launch. This clears stale local
            // sessions (e.g. account deleted remotely) before onboarding/profile writes.
            _ = try await client.auth.refreshSession()
            return true
        } catch {
            let mapped = error.asDomainError
            if mapped == .networkError {
                // Offline: keep local session and let app continue.
                return true
            }

            #if DEBUG
            print("⚠️ [Auth] Initial session validation failed: \(mapped.localizedDescription). Clearing local session.")
            #endif
            clearSession()
            return false
        }
    }

    private func metadataFromAppleName(_ appleName: AppleUserName?) -> [String: AnyJSON]? {
        guard let appleName else { return nil }

        let given = appleName.givenName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let family = appleName.familyName?.trimmingCharacters(in: .whitespacesAndNewlines)

        var payload: [String: AnyJSON] = [:]
        if let given, !given.isEmpty {
            payload["given_name"] = .string(given)
        }
        if let family, !family.isEmpty {
            payload["family_name"] = .string(family)
        }

        let fullName = [given, family]
            .compactMap { $0 }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !fullName.isEmpty {
            payload["full_name"] = .string(fullName)
        }

        return payload.isEmpty ? nil : payload
    }

    private func signInWithAppleSession(credentials: AppleSignInResult) async throws -> Session {
        let nonceForVerification = AppleIDTokenClaims.nonceForVerification(
            rawNonce: credentials.nonce,
            idToken: credentials.idToken
        )

        do {
            return try await client.auth.signInWithIdToken(
                credentials: .init(
                    provider: .apple,
                    idToken: credentials.idToken,
                    nonce: nonceForVerification
                )
            )
        } catch {
            let nativeError = error
            guard shouldRetryAppleSignInViaOAuth(after: nativeError),
                  let redirectURL = config.resetPasswordRedirectURL else {
                throw nativeError
            }

            #if DEBUG
            print("⚠️ [Auth] Native Apple sign-in token validation failed; trying OAuth fallback.")
            #endif

            do {
                return try await client.auth.signInWithOAuth(
                    provider: .apple,
                    redirectTo: redirectURL
                )
            } catch {
                #if DEBUG
                print("❌ [Auth] Apple OAuth fallback failed after native token validation error.")
                #endif
                throw nativeError
            }
        }
    }

    private func shouldRetryAppleSignInViaOAuth(after error: Error) -> Bool {
        if let authError = error as? AuthError,
           case .api(let message, let errorCode, _, _) = authError {
            let lowercasedMessage = message.lowercased()

            if errorCode == .unexpectedAudience {
                return true
            }

            if lowercasedMessage.contains("invalid issuer") {
                return true
            }

            if lowercasedMessage.contains("appleid.apple.com"),
               lowercasedMessage.contains("account.apple.com") {
                return true
            }
        }

        let lowercasedError = "\(error)".lowercased()
        if lowercasedError.contains("invalid issuer") {
            return true
        }

        if lowercasedError.contains("appleid.apple.com"),
           lowercasedError.contains("account.apple.com") {
            return true
        }

        return false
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

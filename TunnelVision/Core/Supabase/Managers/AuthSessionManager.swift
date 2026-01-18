import Foundation
import AuthenticationServices
import Supabase
import Auth
import UIKit

// MARK: - Error Logging Helper

private func logAuthError(_ prefix: String, _ error: Error) {
    #if DEBUG
    print("\(prefix)")
    print("   → error: \(error)")
    print("   → localizedDescription: \(error.localizedDescription)")
    print("   → type: \(type(of: error))")
    
    // Supabase AuthError details
    if let authError = error as? AuthError {
        print("   → AuthError: \(authError)")
    }
    
    // NSError details (often wraps underlying errors)
    let nsError = error as NSError
    print("   → NSError domain: \(nsError.domain), code: \(nsError.code)")
    if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error {
        print("   → underlyingError: \(underlying)")
    }
    if !nsError.userInfo.isEmpty {
        print("   → userInfo: \(nsError.userInfo)")
    }
    #endif
}

/// Returns true if the error looks like a network/connectivity issue rather than an auth failure.
private func isNetworkError(_ error: Error) -> Bool {
    let nsError = error as NSError
    // NSURLErrorDomain codes for offline/network issues
    if nsError.domain == NSURLErrorDomain {
        let offlineCodes: Set<Int> = [
            NSURLErrorNotConnectedToInternet,   // -1009
            NSURLErrorNetworkConnectionLost,    // -1005
            NSURLErrorTimedOut,                 // -1001
            NSURLErrorCannotFindHost,           // -1003
            NSURLErrorCannotConnectToHost,      // -1004
            NSURLErrorDNSLookupFailed,          // -1006
            NSURLErrorDataNotAllowed,           // -1020
            NSURLErrorInternationalRoamingOff   // -1018
        ]
        return offlineCodes.contains(nsError.code)
    }
    // Check underlying error recursively
    if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error {
        return isNetworkError(underlying)
    }
    return false
}

/// Owns auth/session flows while syncing state back to AuthStore.
@MainActor
final class AuthSessionManager {
    private let client: SupabaseClient
    private let store: AuthStore
    private let authFlowManager: AuthFlowManager?
    private let avatarStore: AvatarStore
    private var appleSignInCoordinator: AppleSignInCoordinator?

    private static var bootstrappedClientIds = Set<ObjectIdentifier>()
    private static var listenerClientIds = Set<ObjectIdentifier>()
    private var clientId: ObjectIdentifier { ObjectIdentifier(client) }
    
    /// Key for persisting "was authenticated" flag
    private nonisolated static let wasAuthenticatedKey = "AuthSessionManager.wasAuthenticated"
    private nonisolated static let lastUserIdKey = "AuthSessionManager.lastUserId"
    
    /// Persists that we have a valid session (for offline fallback)
    private func markAuthenticated(userId: String) {
        UserDefaults.standard.set(true, forKey: Self.wasAuthenticatedKey)
        UserDefaults.standard.set(userId, forKey: Self.lastUserIdKey)
    }
    
    /// Clears the authenticated flag (on explicit sign-out)
    private func clearAuthenticatedFlag() {
        UserDefaults.standard.removeObject(forKey: Self.wasAuthenticatedKey)
        UserDefaults.standard.removeObject(forKey: Self.lastUserIdKey)
    }
    
    /// Returns true if user was previously authenticated (offline fallback)
    private var wasAuthenticated: Bool {
        UserDefaults.standard.bool(forKey: Self.wasAuthenticatedKey)
    }

    nonisolated static func lastAuthenticatedUserId() -> UUID? {
        guard let raw = UserDefaults.standard.string(forKey: Self.lastUserIdKey),
              let id = UUID(uuidString: raw) else {
            return nil
        }
        return id
    }

    func clearAppleCoordinator() {
        appleSignInCoordinator = nil
    }

    init(
        client: SupabaseClient,
        store: AuthStore,
        authFlowManager: AuthFlowManager? = nil,
        avatarStore: AvatarStore
    ) {
        self.client = client
        self.store = store
        self.authFlowManager = authFlowManager
        self.avatarStore = avatarStore
    }

    func bootstrapSession() {
        guard Self.bootstrappedClientIds.insert(clientId).inserted else { return }
        Task { [weak self] in
            guard let self else { return }
            
            // ✅ Timeout for entire bootstrap to ensure splash never hangs forever
            let bootstrapTimeout: UInt64 = 8_000_000_000 // 8 seconds
            
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    await self.performBootstrap()
                }
                group.addTask {
                    try? await Task.sleep(nanoseconds: bootstrapTimeout)
                    #if DEBUG
                    print("⚠️ AuthSessionManager: Bootstrap timeout reached")
                    #endif
                }
                // Wait for whichever finishes first
                await group.next()
                group.cancelAll()
            }

            self.store.update(isLoading: false, isInitialized: true)
            #if DEBUG
            print("✅ AuthSessionManager: Initialization complete (isInitialized=true)")
            #endif
        }
    }
    
    /// Core bootstrap logic - extracted for timeout wrapper
    private func performBootstrap() async {
        do {
            let session: Session? = try await self.client.auth.session
            if let user = session?.user {
                #if DEBUG
                print("✅ AuthSessionManager: Found existing session for user \(user.id)")
                #endif
                self.markAuthenticated(userId: user.id.uuidString)
                await self.updateAuthState(user: user)
                
                // ✅ FIRE AND FORGET: Refresh session in background
                // Don't block app initialization - user can see cached data immediately
                // If refresh fails, we'll handle it on the next API call
                Task { [weak self] in
                    self?.refreshSession { success, error in
                        #if DEBUG
                        if success {
                            print("✅ AuthSessionManager: Background session refresh succeeded")
                        } else {
                            print("⚠️ AuthSessionManager: Background session refresh failed: \(error ?? "unknown")")
                        }
                        #endif
                    }
                }
            } else {
                #if DEBUG
                print("❌ AuthSessionManager: No user in existing session")
                #endif
                // Session is nil — could be offline or truly logged out
                // If we were previously authenticated, assume offline and keep state
                if self.wasAuthenticated {
                    #if DEBUG
                    print("📶 AuthSessionManager: No session but was authenticated — assuming offline")
                    #endif
                    // Keep isAuthenticated true so we don't kick to login
                    self.store.update(isAuthenticated: true)
                } else {
                    await self.updateAuthState(user: nil)
                }
            }
        } catch {
            logAuthError("❌ AuthSessionManager: Session lookup failed", error)
            // If offline or was previously authenticated, keep auth state
            if isNetworkError(error) || self.wasAuthenticated {
                #if DEBUG
                print("📶 AuthSessionManager: Offline detected, preserving session state")
                #endif
                if self.wasAuthenticated {
                    self.store.update(isAuthenticated: true)
                }
            } else {
                // Genuine auth error (invalid/expired token, etc.) — clear session
                await self.updateAuthState(user: nil)
            }
        }
    }

    func setupAuthStateListener() {
        guard Self.listenerClientIds.insert(clientId).inserted else { return }
        Task { [weak self] in
            guard let self else { return }
            for await (event, session) in self.client.auth.authStateChanges {
                switch event {
                case .initialSession, .signedIn, .tokenRefreshed:
                    if let user = session?.user {
                        await self.updateAuthState(user: user)
                    }
                case .signedOut, .userDeleted:
                    await self.updateAuthState(user: nil)
                default:
                    break
                }
            }
        }
    }

    /// Explicitly refreshes the current session. On network failure, preserves current auth state.
    func refreshSession(completion: ((Bool, String?) -> Void)? = nil) {
        Task { [weak self] in
            // ✅ Always call completion to avoid hanging continuations
            guard let self else {
                completion?(false, "Manager deallocated")
                return
            }
            // If there's no authenticated user, skip refresh to avoid sessionMissing noise.
            guard self.store.isAuthenticated else {
                completion?(true, nil)
                return
            }
            do {
                let session = try await client.auth.refreshSession()
                await self.updateAuthState(user: session.user)
                completion?(true, nil)
            } catch {
                logAuthError("❌ AuthSessionManager: refreshSession failed", error)
                // If offline, keep current auth state — don't log user out
                if isNetworkError(error) {
                    #if DEBUG
                    print("📶 AuthSessionManager: Offline during refresh, keeping current session")
                    #endif
                    completion?(false, "Offline — will retry when connected")
                } else {
                    // Genuine auth failure (token revoked, expired, etc.) — clear session
                    await self.updateAuthState(user: nil)
                    completion?(false, error.localizedDescription)
                }
            }
        }
    }

    func sendPasswordReset(email: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            guard let self else { return }
            do {
                try await self.client.auth.resetPasswordForEmail(email, redirectTo: SupabaseConfig.resetPasswordRedirectURL)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }

    func signInWithApple(completion: @escaping (Bool, String?) -> Void) {
        #if DEBUG
        print("📲 [AuthSessionManager] Starting Sign in with Apple")
        #endif
        let nonce = CryptoUtils.randomNonceString()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = CryptoUtils.sha256(nonce)

        let coordinator = AppleSignInCoordinator(
            client: client,
            store: store,
            manager: self,
            authFlowManager: authFlowManager,
            nonce: nonce,
            completion: completion
        )
        appleSignInCoordinator = coordinator

        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = coordinator
        controller.presentationContextProvider = coordinator
        DispatchQueue.main.async {
            controller.performRequests()
        }
    }

    func signUp(email: String, password: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await self.client.auth.signUp(email: email, password: password)

                let existingSession = try? await self.client.auth.session
                if existingSession == nil {
                    do {
                        let signInResult = try await self.client.auth.signIn(email: email, password: password)
                        await self.updateAuthState(user: signInResult.user)
                    } catch {
                        completion(false, error.localizedDescription)
                        return
                    }
                } else {
                    await self.updateAuthState(user: existingSession?.user)
                }

                authFlowManager?.currentState = .profileUsername
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }

    func signIn(email: String, password: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await self.client.auth.signIn(email: email, password: password)
                await self.updateAuthState(user: result.user)
                authFlowManager?.currentState = .complete
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }

    func signOut(completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self] in
            guard let self else { return }
            do {
                try await client.auth.signOut()
                // Clear the "was authenticated" flag on explicit sign-out
                self.clearAuthenticatedFlag()
                await self.updateAuthState(user: nil)
                completion(true, nil)
                self.clearAppleCoordinator()
            } catch {
                self.store.update(error: error.localizedDescription)
                completion(false, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Deep Link Handling
    
    /// Handles deep link URLs for auth callbacks (password reset, OAuth).
    @discardableResult
    func handleAuthURL(_ url: URL) async -> Bool {
        do {
            let isRecovery = url.absoluteString.lowercased().contains("type=recovery")
            if isRecovery {
                await MainActor.run {
                    authFlowManager?.currentState = .passwordReset
                }
            }
            let session = try await client.auth.session(from: url)
            await updateAuthState(user: session.user)
            return true
        } catch {
            #if DEBUG
            print("❌ handleAuthURL failed: \(error.localizedDescription)")
            #endif
            return false
        }
    }
    
    /// Updates the user's password.
    func updatePassword(_ newPassword: String) async throws {
        try await client.auth.update(user: UserAttributes(password: newPassword))
    }
    
    /// Refreshes session with retry logic for transient failures.
    func refreshSessionWithRetry(retries: Int = 1, delay: TimeInterval = 2, completion: ((Bool, String?) -> Void)? = nil) {
        refreshSession { [weak self] success, error in
            guard !success, retries > 0 else {
                completion?(success, error)
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.refreshSession { successRetry, errorRetry in
                    completion?(successRetry, errorRetry)
                }
            }
        }
    }

    // MARK: - Profile Completion

    enum ProfileCompletionStatus {
        case complete
        case needsProfile
    }

    func checkProfileCompletion(userId: UUID) async throws -> ProfileCompletionStatus {
        struct ProfileRow: Decodable {
            let username: String?
            let displayName: String?
        }

        let rows: [ProfileRow] = try await client.from("user_profiles")
            .select("id, username, displayName")
            .eq("id", value: userId.uuidString)
            .limit(1)
            .execute()
            .value

        guard let row = rows.first else { return .needsProfile }
        let trimmedUsername = row.username?.trimmed ?? ""
        let trimmedDisplayName = row.displayName?.trimmed ?? ""
        let isDefaultUsername = trimmedUsername.lowercased().hasPrefix("user_")
        let isDefaultDisplay = trimmedDisplayName.isEmpty || trimmedDisplayName.lowercased() == "new user"

        if !trimmedUsername.isEmpty,
           !trimmedDisplayName.isEmpty,
           !isDefaultUsername,
           !isDefaultDisplay {
            return .complete
        }
        return .needsProfile
    }

    // MARK: - Push Notifications

    /// Registers this device's APNs token with Supabase.
    func registerPushDeviceToken(_ token: String) {
        #if DEBUG
        print("📲 [AuthSessionManager] Registering device token: \(token)")
        #endif
        Task { [client, weak self] in
            guard let userId = self?.store.currentUser?.id else {
                #if DEBUG
                print("⚠️ [AuthSessionManager] No user; skipping token registration")
                #endif
                return
            }

            do {
                struct TokenPayload: Encodable {
                    let user_id: String
                    let token: String
                    let platform: String
                    let updated_at: String
                }

                let now = Date().toISO8601()
                let payload = TokenPayload(
                    user_id: userId.uuidString,
                    token: token,
                    platform: "ios",
                    updated_at: now
                )

                _ = try await client.from("device_tokens")
                    .upsert(payload, onConflict: "user_id,token")
                    .execute()

                #if DEBUG
                print("✅ [AuthSessionManager] Device token registered")
                #endif
            } catch {
                #if DEBUG
                print("❌ [AuthSessionManager] Token registration failed: \(error.localizedDescription)")
                #endif
            }
        }
    }

    // MARK: - Private helpers

    @MainActor
    func updateAuthState(user: User?) async {
        store.update(
            isAuthenticated: user != nil,
            user: user,
            profile: user == nil ? nil : store.userProfile
        )

        if let user {
            // Persist that we're authenticated (for offline fallback)
            markAuthenticated(userId: user.id.uuidString)
            // Coordination: We still need a way to trigger profile fetch.
            // Senior Perspective: Use a notification or an observer in ProfileManager.
            NotificationCenter.default.post(name: .userSessionStarted, object: user.id)
        } else {
            avatarStore.reset()
        }
    }
}

extension Notification.Name {
    static let userSessionStarted = Notification.Name("userSessionStarted")
}

// MARK: - Apple Sign-in Coordinator

final class AppleSignInCoordinator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private let client: SupabaseClient
    private let store: AuthStore
    private weak var manager: AuthSessionManager?
    private weak var authFlowManager: AuthFlowManager?
    private let nonce: String
    private let completion: (Bool, String?) -> Void

    init(
        client: SupabaseClient,
        store: AuthStore,
        manager: AuthSessionManager,
        authFlowManager: AuthFlowManager?,
        nonce: String,
        completion: @escaping (Bool, String?) -> Void
    ) {
        self.client = client
        self.store = store
        self.manager = manager
        self.authFlowManager = authFlowManager
        self.nonce = nonce
        self.completion = completion
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        KeyWindowProvider.keyWindow() ?? UIWindow()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        #if DEBUG
        print("✅ [AppleSignInCoordinator] didCompleteWithAuthorization")
        #endif
        guard let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let appleIDToken = appleIDCredential.identityToken,
              let idTokenString = String(data: appleIDToken, encoding: .utf8) else {
            completion(false, "Unable to fetch identity token")
            return
        }
        Task { [weak self] in
            guard let self, let manager = self.manager else { return }
            do {
                let session = try await self.client.auth.signInWithIdToken(credentials: .init(provider: .apple, idToken: idTokenString, nonce: nonce))
                let user = session.user
                #if DEBUG
                print("✅ [AppleSignInCoordinator] Supabase signInWithApple succeeded for user \(user.id)")
                #endif
                await manager.updateAuthState(user: user)
                
                // Coordination: We need to check if profile exists. 
                // Using shared manager for now as a bridge, or moving this logic to coordinator.
                do {
                    let status = try await manager.checkProfileCompletion(userId: user.id)
                    await MainActor.run {
                        self.authFlowManager?.currentState = (status == .needsProfile) ? AuthState.profileUsername : AuthState.complete
                        self.completion(true, nil)
                        manager.clearAppleCoordinator()
                    }
                } catch {
                    await MainActor.run {
                        self.completion(false, "Unable to load profile.")
                        self.authFlowManager?.reset()
                        manager.clearAppleCoordinator()
                    }
                }
            } catch {
                logAuthError("❌ [AppleSignInCoordinator] signInWithApple failed", error)
                self.completion(false, error.localizedDescription)
                manager.clearAppleCoordinator()
            }
        }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        logAuthError("❌ [AppleSignInCoordinator] didCompleteWithError", error)
        
        // Provide better error messages for common ASAuthorization errors
        var userMessage = error.localizedDescription
        if let authError = error as? ASAuthorizationError {
            let code = authError.code
            if code == .canceled {
                userMessage = "Sign in was canceled"
            } else if code == .failed {
                userMessage = "Sign in failed. Please try again."
            } else if code == .invalidResponse {
                userMessage = "Invalid response from Apple. Please try again."
            } else if code == .notHandled {
                userMessage = "Sign in request was not handled."
            } else if code == .notInteractive {
                userMessage = "Sign in requires user interaction."
            } else {
                userMessage = "Sign in failed: \(error.localizedDescription)"
            }
        }
        
        completion(false, userMessage)
        manager?.clearAppleCoordinator()
    }
}

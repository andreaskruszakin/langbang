import Foundation
import AuthenticationServices
import Supabase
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

/// Owns auth/session flows while syncing state back to SupabaseManager.
final class AuthSessionManager {
    private unowned let owner: SupabaseManager
    private var appleSignInCoordinator: AppleSignInCoordinator?
    
    /// Key for persisting "was authenticated" flag
    private static let wasAuthenticatedKey = "AuthSessionManager.wasAuthenticated"
    private static let lastUserIdKey = "AuthSessionManager.lastUserId"
    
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

    func clearAppleCoordinator() {
        appleSignInCoordinator = nil
    }

    init(owner: SupabaseManager) {
        self.owner = owner
    }

    func bootstrapSession() {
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
                    print("⚠️ SupabaseManager: Bootstrap timeout reached")
                    #endif
                }
                // Wait for whichever finishes first
                await group.next()
                group.cancelAll()
            }

            await MainActor.run { [weak owner] in
                owner?.isLoading = false
                owner?.isInitialized = true
                #if DEBUG
                print("✅ SupabaseManager: Initialization complete (isInitialized=true)")
                #endif
            }
        }
    }
    
    /// Core bootstrap logic - extracted for timeout wrapper
    private func performBootstrap() async {
            do {
                let session: Session? = try await self.owner.client.auth.session
                if let user = session?.user {
                    #if DEBUG
                    print("✅ SupabaseManager: Found existing session for user \(user.id)")
                    #endif
                    self.markAuthenticated(userId: user.id.uuidString)
                    await self.updateAuthState(user: user)
                    
                    // ✅ Proactively refresh to ensure fresh tokens (with timeout)
                    // Don't block initialization forever if network is slow
                    await withTaskGroup(of: Void.self) { group in
                        group.addTask {
                            await withCheckedContinuation { continuation in
                                self.refreshSession { _, _ in
                                    continuation.resume()
                                }
                            }
                        }
                        group.addTask {
                            // Timeout after 5 seconds - proceed anyway
                            try? await Task.sleep(nanoseconds: 5_000_000_000)
                        }
                        // Wait for whichever finishes first
                        await group.next()
                        group.cancelAll()
                    }
                    #if DEBUG
                    print("✅ SupabaseManager: Session refresh completed or timed out")
                    #endif
                } else {
                    #if DEBUG
                    print("❌ SupabaseManager: No user in existing session")
                    #endif
                    // Session is nil — could be offline or truly logged out
                    // If we were previously authenticated, assume offline and keep state
                    if self.wasAuthenticated {
                        #if DEBUG
                        print("📶 SupabaseManager: No session but was authenticated — assuming offline")
                        #endif
                        // Keep isAuthenticated true so we don't kick to login
                        await MainActor.run { [weak owner] in
                            owner?.isAuthenticated = true
                        }
                    } else {
                        await self.updateAuthState(user: nil)
                    }
                }
            } catch {
                logAuthError("❌ SupabaseManager: Session lookup failed", error)
                // If offline or was previously authenticated, keep auth state
                if isNetworkError(error) || self.wasAuthenticated {
                    #if DEBUG
                    print("📶 SupabaseManager: Offline detected, preserving session state")
                    #endif
                    if self.wasAuthenticated {
                        await MainActor.run { [weak owner] in
                            owner?.isAuthenticated = true
                        }
                    }
                } else {
                    // Genuine auth error (invalid/expired token, etc.) — clear session
                    await self.updateAuthState(user: nil)
            }
        }
    }

    func setupAuthStateListener() {
        Task { [weak self] in
            guard let self else { return }
            for await (event, session) in self.owner.client.auth.authStateChanges {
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
        Task { [weak self, weak owner] in
            // ✅ Always call completion to avoid hanging continuations
            guard let self, let owner else {
                await MainActor.run { completion?(false, "Manager deallocated") }
                return
            }
            // If there's no authenticated user, skip refresh to avoid sessionMissing noise.
            guard owner.isAuthenticated else {
                await MainActor.run { completion?(true, nil) }
                return
            }
            do {
                let session = try await owner.client.auth.refreshSession()
                await self.updateAuthState(user: session.user)
                await MainActor.run { completion?(true, nil) }
            } catch {
                logAuthError("❌ SupabaseManager: refreshSession failed", error)
                // If offline, keep current auth state — don't log user out
                if isNetworkError(error) {
                    #if DEBUG
                    print("📶 SupabaseManager: Offline during refresh, keeping current session")
                    #endif
                    await MainActor.run { completion?(false, "Offline — will retry when connected") }
                } else {
                    // Genuine auth failure (token revoked, expired, etc.) — clear session
                    await self.updateAuthState(user: nil)
                    await MainActor.run { completion?(false, error.localizedDescription) }
                }
            }
        }
    }

    func sendPasswordReset(email: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak owner] in
            guard let owner else { return }
            do {
                try await owner.authService.resetPassword(email: email, redirectTo: SupabaseConfig.resetPasswordRedirectURL)
                await MainActor.run { completion(true, nil) }
            } catch {
                await MainActor.run { completion(false, error.localizedDescription) }
            }
        }
    }

    func signInWithApple(completion: @escaping (Bool, String?) -> Void) {
        #if DEBUG
        print("📲 [AuthSessionManager] Starting Sign in with Apple")
        #endif
        let nonce = SupabaseManager.randomNonceString()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = SupabaseManager.sha256(nonce)

        let coordinator = AppleSignInCoordinator(owner: owner, manager: self, nonce: nonce, completion: completion)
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
                guard let result = try await self.owner.authService.signUp(email: email, password: password) else {
                    completion(false, "Sign up failed. Try again.")
                    return
                }

                let existingSession = try? await self.owner.client.auth.session
                if existingSession == nil {
                    do {
                        let signInResult = try await self.owner.authService.signIn(email: email, password: password)
                        await self.updateAuthState(user: signInResult.user)
                    } catch {
                        completion(false, error.localizedDescription)
                        return
                    }
                } else {
                    await self.updateAuthState(user: result.user)
                }

                await MainActor.run { AuthFlowManager.shared.currentState = .profileUsername }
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
                let result = try await self.owner.authService.signIn(email: email, password: password)
                await self.updateAuthState(user: result.user)
                await MainActor.run { AuthFlowManager.shared.currentState = .complete }
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }

    func signOut(completion: @escaping (Bool, String?) -> Void) {
        Task { [weak self, weak owner] in
            guard let self, let owner else { return }
            do {
                try await owner.authService.signOut()
                // Clear the "was authenticated" flag on explicit sign-out
                self.clearAuthenticatedFlag()
                await self.updateAuthState(user: nil)
                await MainActor.run { completion(true, nil) }
                self.clearAppleCoordinator()
            } catch {
                await MainActor.run {
                    owner.error = error.localizedDescription
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    // MARK: - Private helpers

    @MainActor
    func updateAuthState(user: User?) async {
        owner.currentUser = user
        owner.isAuthenticated = user != nil

        if let user {
            // Persist that we're authenticated (for offline fallback)
            markAuthenticated(userId: user.id.uuidString)
            owner.profileManager.fetchUserProfile()
        } else {
            owner.userProfile = nil
            AvatarStore.shared.reset()
        }
    }
}

// MARK: - Apple Sign-in Coordinator

final class AppleSignInCoordinator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private weak var owner: SupabaseManager?
    private weak var manager: AuthSessionManager?
    private let nonce: String
    private let completion: (Bool, String?) -> Void

    init(owner: SupabaseManager, manager: AuthSessionManager, nonce: String, completion: @escaping (Bool, String?) -> Void) {
        self.owner = owner
        self.manager = manager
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
        guard let owner,
              let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let appleIDToken = appleIDCredential.identityToken,
              let idTokenString = String(data: appleIDToken, encoding: .utf8) else {
            completion(false, "Unable to fetch identity token")
            return
        }
        Task { [weak self, weak owner, weak manager] in
            guard let owner = owner, let manager = manager else {
                manager?.clearAppleCoordinator()
                return
            }
            guard let self else {
                manager.clearAppleCoordinator()
                return
            }
            do {
                let user = try await owner.authService.signInWithApple(idToken: idTokenString, nonce: nonce)
                #if DEBUG
                print("✅ [AppleSignInCoordinator] Supabase signInWithApple succeeded for user \(user.id)")
                #endif
                await manager.updateAuthState(user: user)
                owner.checkIfUserProfileExists(userId: user.id.uuidString) { success, message in
                    guard success else {
                        self.completion(false, message ?? "Unable to load profile.")
                        AuthFlowManager.shared.reset()
                        manager.clearAppleCoordinator()
                        return
                    }

                    AuthFlowManager.shared.currentState = (message == "profile_needed") ? .profileUsername : .complete
                    self.completion(true, nil)
                    manager.clearAppleCoordinator()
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


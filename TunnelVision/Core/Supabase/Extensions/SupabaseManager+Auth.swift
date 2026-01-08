import Foundation
import Auth

/// Authentication-related methods for SupabaseManager.
extension SupabaseManager {
    
    // MARK: - Password Reset
    
    /// Sends a password reset email to the specified address.
    func sendPasswordReset(email: String, completion: @escaping (Bool, String?) -> Void) {
        authManager.sendPasswordReset(email: email, completion: completion)
    }
    
    /// Handles deep link URLs for auth callbacks (password reset, OAuth).
    @discardableResult
    func handleAuthURL(_ url: URL) async -> Bool {
        do {
            let isRecovery = url.absoluteString.lowercased().contains("type=recovery")
            if isRecovery {
                await MainActor.run {
                    AuthFlowManager.shared.currentState = .passwordReset
                }
            }
            let session = try await client.auth.session(from: url)
            await authManager.updateAuthState(user: session.user)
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
    
    // MARK: - Sign Out
    
    /// Signs out the current user.
    func signOut(completion: @escaping (Bool, String?) -> Void) {
        authManager.signOut(completion: completion)
    }
    
    // MARK: - Social Authentication
    
    /// Initiates Sign in with Apple flow.
    func signInWithApple(completion: @escaping (Bool, String?) -> Void) {
        #if DEBUG
        print("📲 [SupabaseManager] signInWithApple invoked")
        #endif
        authManager.signInWithApple { success, message in
            #if DEBUG
            print("📲 [SupabaseManager] signInWithApple completed success=\(success) error=\(message ?? "nil")")
            #endif
            completion(success, message)
        }
    }
    
    // MARK: - Email/Password Auth
    
    /// Signs up a new user with email and password.
    func signUp(email: String, password: String, completion: @escaping (Bool, String?) -> Void) {
        authManager.signUp(email: email, password: password, completion: completion)
    }
    
    /// Signs in an existing user with email and password.
    func signIn(email: String, password: String, completion: @escaping (Bool, String?) -> Void) {
        authManager.signIn(email: email, password: password, completion: completion)
    }
    
    // MARK: - Session Management
    
    /// Refreshes the current session.
    func refreshSession(completion: ((Bool, String?) -> Void)? = nil) {
        authManager.refreshSession(completion: completion)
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
    
    // MARK: - Push Notifications
    
    /// Registers this device's APNs token with Supabase.
    func registerPushDeviceToken(_ token: String) {
        #if DEBUG
        print("📲 [SupabaseManager] Registering device token: \(token)")
        #endif
        Task { [client, weak self] in
            guard let userId = self?.currentUser?.id else {
                #if DEBUG
                print("⚠️ [SupabaseManager] No user; skipping token registration")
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
                
                let now = ISO8601DateFormatter().string(from: Date())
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
                print("✅ [SupabaseManager] Device token registered")
                #endif
            } catch {
                #if DEBUG
                print("❌ [SupabaseManager] Token registration failed: \(error.localizedDescription)")
                #endif
            }
        }
    }
}

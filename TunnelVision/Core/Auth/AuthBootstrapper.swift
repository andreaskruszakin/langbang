import Foundation
import Supabase

/// Handles auth session bootstrap and state listener setup.
/// Extracted from the legacy monolith to separate concerns.
@MainActor
final class AuthBootstrapper {
    
    private let authManager: AuthSessionManager
    private var hasBootstrapped = false
    
    // MARK: - Init
    
    init(authManager: AuthSessionManager) {
        self.authManager = authManager
    }
    
    // MARK: - Methods
    
    /// Bootstraps auth session and sets up state listener.
    /// Safe to call multiple times (will only run once).
    func bootstrap() {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true
        
        #if DEBUG
        print("🔐 [AuthBootstrapper] Starting bootstrap")
        #endif
        
        authManager.bootstrapSession()
        authManager.setupAuthStateListener()
        
        #if DEBUG
        print("✅ [AuthBootstrapper] Bootstrap complete")
        #endif
    }
}

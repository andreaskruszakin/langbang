import Foundation
import Combine

/// Coordinates global app reactions to authentication state changes.
/// e.g. Redirecting to login on session expiry, or showing global alerts.
@MainActor
public final class AuthCoordinator: ObservableObject {
    private let authStore: AuthStore
    private let authFlowManager: AuthFlowManager
    private var cancellables = Set<AnyCancellable>()
    
    public init(authStore: AuthStore, authFlowManager: AuthFlowManager) {
        self.authStore = authStore
        self.authFlowManager = authFlowManager
        setupObservations()
    }
    
    private func setupObservations() {
        // Observe errors for specific session-related failures
        authStore.$error
            .compactMap { $0 }
            .sink { [weak self] error in
                self?.handleGlobalError(error)
            }
            .store(in: &cancellables)
            
        // Observe authentication changes for forced sign-outs
        authStore.$isAuthenticated
            .dropFirst()
            .sink { [weak self] isAuthenticated in
                if !isAuthenticated {
                    #if DEBUG
                    print("🚪 [AuthCoordinator] User unauthenticated - ensuring state reset")
                    #endif
                    self?.authFlowManager.reset()
                }
            }
            .store(in: &cancellables)
    }
    
    private func handleGlobalError(_ error: String) {
        let sessionErrors = ["JWT expired", "session expired", "invalid_grant"]
        if sessionErrors.contains(where: { error.lowercased().contains($0) }) {
            #if DEBUG
            print("⚠️ [AuthCoordinator] Session error detected: \(error). Forcing reset.")
            #endif
            authStore.reset()
        }
    }
}

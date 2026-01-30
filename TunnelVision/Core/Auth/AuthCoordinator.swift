import Combine
import Foundation
import Observation

/// Coordinates global app reactions to authentication state changes.
/// e.g. Clearing global caches or handling session-level side effects.
@MainActor
@Observable
final class AuthCoordinator {
    private let authStore: AuthStore
    private let avatarStore: AvatarStore
    private let pushService: PushNotificationService
    private var cancellables = Set<AnyCancellable>()
    
    private var pendingPushToken: String?
    private var lastAuthError: AuthError?
    private var lastIsAuthenticated: Bool?
    
    init(
        authStore: AuthStore,
        avatarStore: AvatarStore,
        pushService: PushNotificationService
    ) {
        self.authStore = authStore
        self.avatarStore = avatarStore
        self.pushService = pushService
        setupObservations()
    }
    
    /// Entry point for device tokens from AppDelegate.
    public func registerPushToken(_ token: String) {
        if let userId = authStore.currentUser?.id {
            pushService.registerDeviceToken(token, for: userId)
        } else {
            // Store token to register once user signs in
            self.pendingPushToken = token
        }
    }
    
    private func setupObservations() {
        // Observe session starts for pending token registration
        authStore.sessionStarted
            .sink { [weak self] userId in
                self?.handleSessionStarted(userId: userId)
            }
            .store(in: &cancellables)

        observeAuthStore()
    }

    private func observeAuthStore() {
        if lastIsAuthenticated == nil {
            lastIsAuthenticated = authStore.isAuthenticated
        }
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = authStore.lastAuthError
            _ = authStore.isAuthenticated
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                let isAuthenticated = self.authStore.isAuthenticated
                if let last = self.lastIsAuthenticated, last != isAuthenticated, !isAuthenticated {
                    self.handleUnauthenticated()
                }
                self.lastIsAuthenticated = isAuthenticated

                if let error = self.authStore.lastAuthError, error != self.lastAuthError {
                    self.lastAuthError = error
                    self.handleGlobalAuthError(error)
                }

                self.observeAuthStore()
            }
        }
    }
    
    private func handleSessionStarted(userId: UUID) {
        if let token = pendingPushToken {
            pushService.registerDeviceToken(token, for: userId)
            pendingPushToken = nil
        }
    }
    
    private func handleUnauthenticated() {
        avatarStore.reset()
        Task { await SyncTracker.shared.reset() }
    }

    private func handleGlobalAuthError(_ error: AuthError) {
        if case .sessionExpired = error {
            authStore.reset()
        }
    }
}

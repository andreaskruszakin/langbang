import Combine
import Foundation

/// Coordinates global app reactions to authentication state changes.
/// e.g. Clearing global caches or handling session-level side effects.
@MainActor
final class AuthCoordinator: ObservableObject {
    private let authStore: AuthStore
    private let avatarStore: AvatarStore
    private let pushService: PushNotificationService
    private var cancellables = Set<AnyCancellable>()
    
    private var pendingPushToken: String?
    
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

        // Observe errors for specific session-related failures
        authStore.$state
            .map(\.lastAuthError)
            .compactMap { $0 }
            .sink { [weak self] error in
                self?.handleGlobalAuthError(error)
            }
            .store(in: &cancellables)
            
        // Observe unauthentication for global cleanup
        authStore.$state
            .map(\.isAuthenticated)
            .dropFirst()
            .sink { [weak self] isAuthenticated in
                if !isAuthenticated {
                    self?.handleUnauthenticated()
                }
            }
            .store(in: &cancellables)
    }
    
    private func handleSessionStarted(userId: UUID) {
        if let token = pendingPushToken {
            pushService.registerDeviceToken(token, for: userId)
            pendingPushToken = nil
        }
    }
    
    private func handleUnauthenticated() {
        avatarStore.reset()
    }

    private func handleGlobalAuthError(_ error: AuthError) {
        if case .sessionExpired = error {
            authStore.reset()
        }
    }
}

import Combine
import Foundation
import Observation
import WidgetKit

/// Coordinates global app reactions to authentication state changes.
/// e.g. Clearing global caches or handling session-level side effects.
@MainActor
@Observable
final class AuthCoordinator {
    private let authStore: AuthStore
    private let avatarStore: AvatarStore
    private let pushService: PushNotificationService
    private var cancellables = Set<AnyCancellable>()
    private var didRequestWidgetReload = false
    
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

    /// Safe to call on app foreground to ensure widget push token is registered.
    public func syncWidgetTokenIfNeeded() {
        guard let userId = authStore.currentUser?.id else { return }
        if HabitWidgetStorage.loadWidgetPushToken() == nil, !didRequestWidgetReload {
            WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
            didRequestWidgetReload = true
        }
        registerWidgetTokenIfNeeded(userId: userId)
    }
    
    /// Entry point for device tokens from AppDelegate.
    public func registerPushToken(_ token: String) {
        if let userId = authStore.currentUser?.id {
            pushService.registerDeviceToken(token, for: userId)
            registerWidgetTokenIfNeeded(userId: userId)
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

        if let userId = authStore.currentUser?.id {
            registerWidgetTokenIfNeeded(userId: userId)
        }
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
        registerWidgetTokenIfNeeded(userId: userId)
    }

    private func registerWidgetTokenIfNeeded(userId: UUID) {
        guard let token = HabitWidgetStorage.loadWidgetPushToken() else {
            #if DEBUG
            print("🧩 [AuthCoordinator] No widget push token yet.")
            #endif
            return
        }
        guard token != HabitWidgetStorage.loadWidgetPushTokenRegistered() else { return }
        pushService.registerWidgetToken(token, for: userId)
        HabitWidgetStorage.saveWidgetPushTokenRegistered(token)
    }
    
    private func handleUnauthenticated() {
        avatarStore.reset()
        Task { await SyncTracker.shared.reset() }
    }

    private func handleGlobalAuthError(_ error: AuthError) {
        if case .sessionExpired = error {
            authStore.signOut()
        }
    }
}

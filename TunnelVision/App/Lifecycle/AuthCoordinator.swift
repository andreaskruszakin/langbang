import Combine
import Foundation
import Observation
import WidgetKit

/// Coordinates global app reactions to authentication state changes.
/// e.g. Clearing global caches or handling session-level side effects.
@MainActor
@Observable
final class AuthCoordinator: AuthCoordinating {
    private let authStore: AuthStore
    private let avatarStore: AvatarStore
    private let pushService: PushNotificationService
    private let syncTracker: SyncTracker
    private var cancellables = Set<AnyCancellable>()
    private var didRequestWidgetReload = false
    
    private var pendingPushToken: String?
    private var lastDomainError: DomainError?
    private var lastIsAuthenticated: Bool?
    
    init(
        authStore: AuthStore,
        avatarStore: AvatarStore,
        pushService: PushNotificationService,
        syncTracker: SyncTracker
    ) {
        self.authStore = authStore
        self.avatarStore = avatarStore
        self.pushService = pushService
        self.syncTracker = syncTracker
        setupObservations()
    }

    /// Safe to call on app foreground to ensure widget push token is registered.
    public func syncWidgetTokenIfNeeded() {
        guard let userId = authStore.session?.userId else { return }
        if HabitWidgetStorage.loadWidgetPushToken() == nil, !didRequestWidgetReload {
            WidgetCenter.shared.reloadTimelines(ofKind: HabitWidgetConstants.kind)
            didRequestWidgetReload = true
        }
        registerWidgetTokenIfNeeded(userId: userId)
    }
    
    /// Entry point for device tokens from AppDelegate.
    public func registerPushToken(_ token: String) {
        if let userId = authStore.session?.userId {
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

        if let userId = authStore.session?.userId {
            registerWidgetTokenIfNeeded(userId: userId)
        }
    }

    private func observeAuthStore() {
        if lastIsAuthenticated == nil {
            lastIsAuthenticated = authStore.isAuthenticated
        }
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = authStore.lastDomainError
            _ = authStore.isAuthenticated
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                let isAuthenticated = self.authStore.isAuthenticated
                if let last = self.lastIsAuthenticated, last != isAuthenticated, !isAuthenticated {
                    self.handleUnauthenticated()
                }
                self.lastIsAuthenticated = isAuthenticated

                if let error = self.authStore.lastDomainError, error != self.lastDomainError {
                    self.lastDomainError = error
                    self.handleGlobalDomainError(error)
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
            return
        }
        guard token != HabitWidgetStorage.loadWidgetPushTokenRegistered() else { return }
        pushService.registerWidgetToken(token, for: userId)
        HabitWidgetStorage.saveWidgetPushTokenRegistered(token)
    }
    
    private func handleUnauthenticated() {
        avatarStore.reset()
        Task { await syncTracker.reset() }
    }

    private func handleGlobalDomainError(_ error: DomainError) {
        if case .sessionExpired = error {
            authStore.signOut()
        }
    }
}

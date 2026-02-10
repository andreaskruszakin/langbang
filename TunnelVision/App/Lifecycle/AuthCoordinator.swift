import Combine
import Foundation
import Observation
import SuperwallKit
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
    private let analyticsService: AnalyticsServiceProtocol?
    private var cancellables = Set<AnyCancellable>()
    private var didRequestWidgetReload = false
    
    private var pendingPushToken: String?
    private var lastDomainError: DomainError?
    private var lastIsAuthenticated: Bool?
    
    init(
        authStore: AuthStore,
        avatarStore: AvatarStore,
        pushService: PushNotificationService,
        syncTracker: SyncTracker,
        analyticsService: AnalyticsServiceProtocol?
    ) {
        self.authStore = authStore
        self.avatarStore = avatarStore
        self.pushService = pushService
        self.syncTracker = syncTracker
        self.analyticsService = analyticsService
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
            identifySuperwallUser(userId)
            identifyAnalyticsUser(userId)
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
        identifySuperwallUser(userId)
        identifyAnalyticsUser(userId)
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
        resetSuperwallUser()
        resetAnalyticsUser()
        avatarStore.reset()
        Task { await syncTracker.reset() }
    }

    private func identifySuperwallUser(_ userId: UUID) {
        let normalizedId = userId.uuidString.lowercased()
        Superwall.shared.identify(userId: normalizedId)
        Superwall.shared.setUserAttributes([
            "app_user_id": normalizedId,
            "is_authenticated": true
        ])
    }

    private func resetSuperwallUser() {
        Superwall.shared.reset()
        Superwall.shared.setUserAttributes([
            "app_user_id": nil,
            "is_authenticated": false
        ])
    }

    private func identifyAnalyticsUser(_ userId: UUID) {
        guard let analyticsService else { return }
        let normalizedId = userId.uuidString.lowercased()
        analyticsService.setUserId(normalizedId)
        analyticsService.setUserProperty("is_authenticated", value: "true")
    }

    private func resetAnalyticsUser() {
        guard let analyticsService else { return }
        analyticsService.setUserProperty("is_authenticated", value: "false")
        analyticsService.setUserId(nil)
    }

    private func handleGlobalDomainError(_ error: DomainError) {
        if case .sessionExpired = error {
            authStore.signOut()
        }
    }
}

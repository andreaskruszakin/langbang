import Combine
import Foundation
import Observation
import RevenueCat
import WidgetKit

/// Coordinates global app reactions to authentication state changes.
/// e.g. Clearing global caches or handling session-level side effects.
@MainActor
@Observable
final class AuthCoordinator: AuthCoordinating {
    private let authStore: AuthStore
    private let avatarStore: AvatarStore
    private let pushService: PushNotificationServiceProtocol
    private let syncTracker: SyncTracker
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let analyticsService: AnalyticsServiceProtocol?
    private var cancellables = Set<AnyCancellable>()
    private var didRequestWidgetReload = false
    
    private var pendingPushToken: String?
    private var lastDomainError: DomainError?
    private var lastIsAuthenticated: Bool?
    
    init(
        authStore: AuthStore,
        avatarStore: AvatarStore,
        pushService: PushNotificationServiceProtocol,
        syncTracker: SyncTracker,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        analyticsService: AnalyticsServiceProtocol?
    ) {
        self.authStore = authStore
        self.avatarStore = avatarStore
        self.pushService = pushService
        self.syncTracker = syncTracker
        self.subscriptionStatusProvider = subscriptionStatusProvider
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
            identifyRevenueCatUser(userId)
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
        identifyRevenueCatUser(userId)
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
        resetRevenueCatUser()
        resetAnalyticsUser()
        avatarStore.reset()
        Task { await syncTracker.reset() }
    }

    private func identifyRevenueCatUser(_ userId: UUID) {
        let normalizedId = userId.uuidString.lowercased()
        Task {
            do {
                let (customerInfo, _) = try await Purchases.shared.logIn(normalizedId)
                applySubscriptionStatus(from: customerInfo)
            } catch {
                #if DEBUG
                print("[RevenueCat] Failed to log in user: \(error.localizedDescription)")
                #endif
            }
        }

        Purchases.shared.attribution.setAttributes([
            "app_user_id": normalizedId,
            "is_authenticated": "true"
        ])
    }

    private func resetRevenueCatUser() {
        Task {
            do {
                let customerInfo = try await Purchases.shared.logOut()
                applySubscriptionStatus(from: customerInfo)
            } catch {
                #if DEBUG
                print("[RevenueCat] Failed to log out user: \(error.localizedDescription)")
                #endif
                subscriptionStatusProvider.setInactive()
            }
        }

        Purchases.shared.attribution.setAttributes([
            "is_authenticated": "false"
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

    private func applySubscriptionStatus(from customerInfo: CustomerInfo) {
        if let entitlementID = RevenueCatEntitlementResolver.activeEntitlementID(in: customerInfo) {
            subscriptionStatusProvider.setActive(entitlementId: entitlementID)
        } else {
            subscriptionStatusProvider.setInactive()
        }
    }
}

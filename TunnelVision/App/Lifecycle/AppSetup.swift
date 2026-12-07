import Foundation
import SwiftUI
import RevenueCat

@MainActor
final class AppSetup {
    private let container: AppContainer
    private let config: AppConfigProtocol

    init(container: AppContainer, config: AppConfigProtocol) {
        self.container = container
        self.config = config
    }

    func bootstrap() {
        configureCache()
        configureAnalytics()
        // Demo mode has no store account, and RevenueCat would reach the network.
        if !DemoMode.isEnabled {
            configureRevenueCat()
            syncRevenueCatSubscriptionStatus()
        }
        configureDeepLinkManager()
        configureTimerRecovery()
        
        // Trigger lazy initialization of observers
        _ = container.authCoordinator
        _ = container.profileManager
        
        // Start background tasks
        container.authManager.bootstrapSession()
    }

    private func configureAnalytics() {
        guard let analytics = container.analyticsService else {
            #if DEBUG
            print("[Analytics] Amplitude disabled: no AMPLITUDE_API_KEY configured.")
            #endif
            return
        }

        analytics.logEvent("app_bootstrap", parameters: nil)
    }

    private func configureCache() {
        let cache = URLCache(
            memoryCapacity: config.urlCacheMemoryCapacity,
            diskCapacity: config.urlCacheDiskCapacity,
            diskPath: "tunnelvision_urlcache"
        )
        URLCache.shared = cache
    }

    private func configureRevenueCat() {
        #if DEBUG
        Purchases.logLevel = .debug
        #endif

        if !Purchases.isConfigured {
            Purchases.configure(withAPIKey: config.revenueCatAPIKey)
        }

        Purchases.shared.delegate = container.revenueCatCustomerInfoDelegate
    }

    /// Sync local premium gate state from RevenueCat customer info as early as possible.
    private func syncRevenueCatSubscriptionStatus() {
        Task { @MainActor in
            do {
                let customerInfo = try await Purchases.shared.customerInfo()
                if let entitlementID = RevenueCatEntitlementResolver.activeEntitlementID(in: customerInfo) {
                    container.subscriptionStatusProvider.setActive(entitlementId: entitlementID)
                } else {
                    container.subscriptionStatusProvider.setInactive()
                }
            } catch {
                container.subscriptionStatusProvider.setInactive()
                #if DEBUG
                print("[RevenueCat] Failed to sync customer info at launch: \(error.localizedDescription)")
                #endif
            }
        }
    }

    private func configureDeepLinkManager() {
        if let deepLinkMgr = container.deepLinkManager as? DeepLinkManager {
            deepLinkMgr.configure(shieldRepository: container.shieldRepository)
        }
    }

    private func configureTimerRecovery() {
        if let recoveryImpl = container.timerRecoveryCoordinator as? RecoverableTimerCoordinator {
            recoveryImpl.configure(blockingCoordinator: container.blockingCoordinator)
        }
    }
}

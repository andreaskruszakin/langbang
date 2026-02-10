import Foundation
import SwiftUI
import SuperwallKit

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
        configureSuperwall()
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

    private func configureSuperwall() {
        let options = SuperwallOptions()
        // Purchases are currently performed via StoreKit directly (outside Superwall paywall flow),
        // so enable observation to keep Superwall analytics/revenue attribution complete.
        options.shouldObservePurchases = true

        #if DEBUG
        if config.enableSuperwallInDebug {
            Superwall.configure(apiKey: config.superwallAPIKey, options: options)
        }
        #else
        Superwall.configure(apiKey: config.superwallAPIKey, options: options)
        #endif
    }

    private func configureDeepLinkManager() {
        if let deepLinkMgr = container.deepLinkManager as? DeepLinkManager {
            deepLinkMgr.configure(shieldRepository: container.shieldRepository)
        }
    }

    private func configureTimerRecovery() {
        if let recoveryImpl = container.timerRecoveryCoordinator as? RecoverableTimerCoordinator {
            recoveryImpl.configure(blockingCoordinator: container.blockingCoordinator as! BlockingCoordinator)
        }
    }
}

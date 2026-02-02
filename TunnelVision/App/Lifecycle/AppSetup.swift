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
        configureSuperwall()
        configureDeepLinkManager()
        configureTimerRecovery()
        
        // Trigger lazy initialization of observers
        _ = container.authCoordinator
        _ = container.profileManager
        
        // Start background tasks
        container.authManager.bootstrapSession()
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
        #if DEBUG
        if config.enableSuperwallInDebug {
            Superwall.configure(apiKey: config.superwallAPIKey)
        }
        #else
        Superwall.configure(apiKey: config.superwallAPIKey)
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

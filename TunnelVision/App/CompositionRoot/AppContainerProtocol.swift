import Foundation
import Supabase
import SwiftUI

@MainActor
protocol AppInfrastructureContainer {
    var config: AppConfigProtocol { get }
    var authManager: AuthManagerProtocol { get }
    var subscriptionManager: SubscriptionManagerProtocol { get }
    var giftCardOfferManager: GiftCardOfferManaging { get }
    var deepLinkManager: DeepLinkManaging { get }
    var subscriptionStatusProvider: SubscriptionStatusProviding { get }
    
    // Infrastructure & Services
    var authCoordinator: AuthCoordinating { get }
    var focusOrchestrator: FocusServiceProtocol { get }
    var habitWidgetActionProcessor: HabitWidgetActionProcessing { get }
    var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriting { get }
    var scheduleBlockingService: ScheduleBlockingServiceProtocol { get }
    var timerRecoveryCoordinator: RecoverableTimerCoordinatorProtocol { get }
    var habitSystemEngine: HabitSystemEngineProtocol { get }
    var loginStreakService: AuthLoginStreakServiceProtocol { get }
    var shieldRepository: ShieldRepositoryProtocol { get }
    var blockingCoordinator: BlockingCoordinatorProtocol { get }
    var pushNotificationService: PushNotificationServiceProtocol { get }
    var systemServicesBundle: SystemServicesBundleProtocol { get }
    var progressStore: any DayProgressStoreProtocol { get }
}

@MainActor
protocol AppContainerProtocol: PresentationDependencyFactory, AppInfrastructureContainer {
    var authStore: AuthStoreProtocol { get }
    var avatarStore: AvatarStore { get }
    var imageCache: ImageCaching { get }
    var authFlowManager: AuthFlowManagerProtocol { get }
}

// MARK: - Concrete Type Accessors for SwiftUI Environment

extension AppContainerProtocol {
    /// Returns authStore as concrete AuthStore for @Observable environment injection
    var concreteAuthStore: AuthStore {
        authStore as! AuthStore
    }
    
    /// Returns authFlowManager as concrete AuthFlowManager for @Observable environment injection
    var concreteAuthFlowManager: AuthFlowManager {
        authFlowManager as! AuthFlowManager
    }
    
    /// Returns subscriptionManager as concrete SubscriptionManager for @Observable environment injection
    var concreteSubscriptionManager: SubscriptionManager {
        subscriptionManager as! SubscriptionManager
    }
    
    /// Returns giftCardOfferManager as concrete GiftCardOfferManager for @Observable environment injection
    var concreteGiftCardOfferManager: GiftCardOfferManager {
        giftCardOfferManager as! GiftCardOfferManager
    }
    
    /// Returns deepLinkManager as concrete DeepLinkManager for @Observable environment injection
    var concreteDeepLinkManager: DeepLinkManager {
        deepLinkManager as! DeepLinkManager
    }
}

// MARK: - Environment Key

private struct AppContainerKey: EnvironmentKey {
    static let defaultValue: PresentationDependencyFactory? = nil
}

extension EnvironmentValues {
    @MainActor
    var appDependencies: PresentationDependencyFactory {
        get {
            if let deps = self[AppContainerKey.self] {
                return deps
            }
            if let shared = AppContainerRegistry.shared {
                if AppContainerRegistry.isEnvironmentReady && AppContainerRegistry.hasInjectedEnvironment {
                    AppContainerRegistry.logMissingEnvironment()
                }
                return shared
            }
            fatalError("AppContainer must be injected via .withAppContainer(_:).")
        }
        set {
            AppContainerRegistry.hasInjectedEnvironment = true
            self[AppContainerKey.self] = newValue
        }
    }
}

// MARK: - Convenience Extensions for Views

extension View {
    /// Injects app dependencies into the environment.
    @MainActor
    func withAppContainer(_ dependencies: AppContainerProtocol) -> some View {
        let view = self.environment(\.appDependencies, dependencies as PresentationDependencyFactory)
            .environment(dependencies.concreteAuthStore)
            .environment(dependencies.concreteAuthFlowManager)
            .environment(dependencies.avatarStore)
            .environment(dependencies.imageCache as? ImageCache ?? ImageCache())
            
        return view
            .environment(dependencies.concreteSubscriptionManager)
            .environment(dependencies.concreteGiftCardOfferManager)
            .environment(dependencies.concreteDeepLinkManager)
    }
}

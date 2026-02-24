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
    
    // Concrete observable dependencies for SwiftUI environment injection.
    var observableAuthStore: AuthStore { get }
    var observableAuthFlowManager: AuthFlowManager { get }
    var observableGiftCardOfferManager: GiftCardOfferManager { get }
    var observableDeepLinkManager: DeepLinkManager { get }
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
            if let fallback = AppContainerRegistry.shared {
                #if DEBUG
                print("⚠️ AppContainer missing from environment; using registry fallback.")
                #endif
                return fallback
            }
            fatalError("AppContainer must be injected via .withAppContainer(_:).")
        }
        set {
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
            .environment(dependencies.observableAuthStore)
            .environment(dependencies.observableAuthFlowManager)
            .environment(dependencies.avatarStore)
            .environment(dependencies.imageCache as? ImageCache ?? ImageCache())
            
        return view
            .environment(dependencies.observableGiftCardOfferManager)
            .environment(dependencies.observableDeepLinkManager)
    }
}

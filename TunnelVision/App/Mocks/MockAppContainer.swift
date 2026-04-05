import Foundation
import SwiftUI
import Supabase

@MainActor
final class MockAppContainer: AppContainerProtocol, SystemServicesFactory {
    private let live: AppContainer
    let config: AppConfigProtocol

    init() {
        let config = MockConfig()
        self.config = config
        self.live = AppContainer(config: config)
    }

    // MARK: - AppContainerProtocol

    var authStore: AuthStoreProtocol { live.authStore }
    var avatarStore: AvatarStore { live.avatarStore }
    var imageCache: ImageCaching { live.imageCache }
    var authFlowManager: AuthFlowManagerProtocol { live.authFlowManager }
    var observableAuthStore: AuthStore { live.observableAuthStore }
    var observableAuthFlowManager: AuthFlowManager { live.observableAuthFlowManager }
    var observableGiftCardOfferManager: GiftCardOfferManager { live.observableGiftCardOfferManager }
    var observableDeepLinkManager: DeepLinkManager { live.observableDeepLinkManager }

    // MARK: - PresentationDependencyFactory

    var habits: HabitViewModelFactory { live.habits }
    var auth: AuthViewModelFactory { live.auth }
    var profile: ProfileViewModelFactory { live.profile }
    var settings: SettingsViewModelFactory { live.settings }
    var paywall: PaywallViewModelFactory { live.paywall }
    var visions: VisionViewModelFactory { live.visions }
    var limits: LimitsViewModelFactory { live.limits }
    var system: SystemServicesFactory { self }

    var userFacade: UserFacadeProtocol { live.userFacade }
    var visionFacade: VisionFacadeProtocol { live.visionFacade }
    var pushNotificationService: PushNotificationServiceProtocol { live.pushNotificationService }
    var systemServicesBundle: SystemServicesBundleProtocol { live.systemServicesBundle }
    var progressStore: any DayProgressStoreProtocol { live.progressStore }
    var habitEventsBus: HabitEventsBusType { live.habitEventsBus }
    var authResetSignal: AuthResetSignaling { live.authResetSignal }

    // MARK: - SystemServicesFactory

    var urlOpener: URLOpeningProtocol { live.urlOpener }
    var keyboardDismisser: KeyboardDismissingProtocol { live.keyboardDismisser }
    var notificationAuthorizationService: NotificationAuthorizationProviding { live.notificationAuthorizationService }
    var remoteNotificationRegistrar: RemoteNotificationRegisteringProtocol { live.remoteNotificationRegistrar }
    var screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol { live.screenTimeAuthorizationService }
    var subscriptionManager: SubscriptionManagerProtocol { live.subscriptionManager }
    var analyticsService: AnalyticsServiceProtocol? { live.analyticsService }
    var authManager: AuthManagerProtocol { live.authManager }
    var authCoordinator: AuthCoordinating { live.authCoordinator }
    var habitFacade: HabitFacadeProtocol { live.habitFacade }
    var giftCardOfferManager: GiftCardOfferManaging { live.giftCardOfferManager }
    var deepLinkManager: DeepLinkManaging { live.deepLinkManager }
    var shieldRepository: ShieldRepositoryProtocol { live.shieldRepository }
    var subscriptionStatusProvider: SubscriptionStatusProviding { live.subscriptionStatusProvider }
    var subscriptionStorefront: SubscriptionStorefrontProtocol { live.subscriptionStorefront }

    // MARK: - Additional dependencies used in UI

    var contactsService: ContactsServiceProtocol { live.contactsService }
    var habitStatsService: HabitStatsServiceProtocol { live.habitStatsService }
    var hapticService: HapticServiceProtocol { live.hapticService }
    var leaderboardService: LeaderboardServiceProtocol { live.leaderboardService }
    var profileManager: ProfileManagerProtocol { live.profileManager }
    var friendsService: FriendsServiceProtocol { live.friendsService }
    var profileManagerService: ProfileManagerProtocol { live.profileManager }
    var friendsServiceProtocol: FriendsServiceProtocol { live.friendsService }
    var avatarStoreProtocol: AvatarStoreProtocol { live.avatarStore }
    var visionService: VisionServiceProtocol { live.visionService }
    var focusOrchestrator: FocusServiceProtocol { live.focusOrchestrator }
    var habitWidgetActionProcessor: HabitWidgetActionProcessing { live.habitWidgetActionProcessor }
    var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriting { live.habitWidgetSnapshotWriter }
    var scheduleBlockingService: ScheduleBlockingServiceProtocol { live.scheduleBlockingService }
    var timerRecoveryCoordinator: RecoverableTimerCoordinatorProtocol { live.timerRecoveryCoordinator }
    var habitSystemEngine: HabitSystemEngineProtocol { live.habitSystemEngine }
    var loginStreakService: AuthLoginStreakServiceProtocol { live.loginStreakService }
    var blockingCoordinator: BlockingCoordinatorProtocol { live.blockingCoordinator }
    var limitsBlockingService: LimitsBlockingService { live.limitsBlockingService }
}

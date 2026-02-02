import Foundation
import Supabase
import SwiftUI

/// Central composition root for the application.
/// 
/// This class owns all core dependencies and wires them together at app launch.
/// It acts purely as a factory for services and view models.
@MainActor
final class AppContainer: AppContainerProtocol, SystemServicesFactory {
    
    // MARK: - Core Infrastructure
    
    let config: AppConfigProtocol
    
    /// Supabase client and realtime hub
    let clientProvider: SupabaseClientProvider
    
    /// Auth state management (stored as concrete type for internal use)
    private let _authStore: AuthStore
    
    /// Public protocol-conforming accessor
    var authStore: AuthStoreProtocol { _authStore }
    
    // MARK: - Init
    
    /// Creates the composition root with all dependencies.
    init(
        config: AppConfigProtocol,
        clientProvider: SupabaseClientProvider? = nil,
        authStore: AuthStore? = nil
    ) {
        self.config = config
        self.clientProvider = clientProvider ?? SupabaseClientProvider(
            supabaseURL: config.supabaseURL,
            supabaseKey: config.supabaseAnonKey
        )
        self._authStore = authStore ?? AuthStore()
    }

    // MARK: - Auth Services

    lazy var authManager: AuthManagerProtocol = {
        AuthSessionManager(
            client: clientProvider.client,
            store: _authStore,
            profileService: profileService,
            appleSignInService: AppleSignInService(),
            config: config
        )
    }()

    lazy var pushNotificationService: PushNotificationServiceProtocol = {
        PushNotificationService(client: clientProvider.client)
    }()
    
    lazy var authCoordinator: AuthCoordinating = {
        AuthCoordinator(
            authStore: _authStore,
            avatarStore: avatarStore,
            pushService: pushNotificationService as! PushNotificationService,
            syncTracker: syncTracker
        )
    }()

    // MARK: - System Services

    lazy var urlOpener: URLOpening = {
        SystemURLOpener()
    }()

    lazy var keyboardDismisser: KeyboardDismissing = {
        SystemKeyboardDismisser()
    }()

    lazy var notificationAuthorizationService: NotificationAuthorizationProviding = {
        SystemNotificationAuthorizationService()
    }()

    lazy var remoteNotificationRegistrar: RemoteNotificationRegistering = {
        SystemRemoteNotificationRegistrar()
    }()

    lazy var imageCache: ImageCaching = {
        ImageCache()
    }()

    lazy var offlineStore: OfflineStore = {
        OfflineStore()
    }()

    lazy var offlineMutationManager: OfflineMutationManager = {
        OfflineMutationManager(store: offlineStore)
    }()

    lazy var syncTracker: SyncTracker = {
        SyncTracker()
    }()

    lazy var cacheRegistry: CacheRegistry = {
        CacheRegistry()
    }()

    lazy var appGroupManager: AppGroupManager = {
        AppGroupManager()
    }()

    lazy var scheduleBlockingStore: ScheduleBlockingStore = {
        ScheduleBlockingStore(appGroup: appGroupManager)
    }()

    lazy var habitOrderStore: HabitOrderStoring = {
        HabitOrderStore()
    }()

    lazy var progressStore: any DayProgressStoreProtocol = {
        DayProgressStore()
    }()

    lazy var subscriptionStatusProvider: SubscriptionStatusProviding = {
        SuperwallSubscriptionStatusProvider()
    }()
    
    // MARK: - Repositories
    
    lazy var repositoryRegistry: RepositoryRegistry = {
        RepositoryRegistry(
            client: clientProvider.client,
            offlineStore: offlineStore,
            syncTracker: syncTracker,
            offlineMutationManager: offlineMutationManager
        )
    }()
    
    // MARK: - Feature Services
    
    lazy var contactsService: ContactsServiceProtocol = {
        ContactsService()
    }()
    
    lazy var habitStatsService: HabitStatsServiceProtocol = {
        HabitStatsService(habitRepository: repositoryRegistry.habitRepository)
    }()

    lazy var hapticService: HapticServiceProtocol = {
        HapticService()
    }()
    
    // MARK: - User & Profile Services
    
    lazy var profileService: ProfileService = {
        ProfileService(
            profileRepository: repositoryRegistry.profileRepository,
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var profileManager: ProfileManager = {
        ProfileManager(
            store: _authStore,
            service: profileService,
            imageCache: imageCache
        )
    }()

    lazy var friendsService: FriendsService = {
        FriendsService(
            friendRepository: repositoryRegistry.friendRepository,
            profileRepository: repositoryRegistry.profileRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var avatarStore: AvatarStore = {
        AvatarStore()
    }()

    // MARK: - Auth & Subscription
    
    lazy var authFlowManager: AuthFlowManagerProtocol = {
        AuthFlowManager(
            authStore: _authStore,
            persistence: UserDefaultsAuthPersistence(),
            profileStatusProvider: profileService,
            visionProvider: visionService
        )
    }()
    
    lazy var loginStreakService: AuthLoginStreakServiceProtocol = {
        AuthLoginStreakService(
            habitRepository: repositoryRegistry.habitRepository,
            profileRepository: repositoryRegistry.profileRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var subscriptionManager: SubscriptionManagerProtocol = {
        SubscriptionManager(
            visionRepository: repositoryRegistry.visionRepository,
            profileRepository: repositoryRegistry.profileRepository,
            habitRepository: repositoryRegistry.habitRepository,
            authStore: _authStore,
            subscriptionStatusProvider: subscriptionStatusProvider
        )
    }()
    
    lazy var giftCardOfferManager: GiftCardOfferManaging = {
        GiftCardOfferManager(
            persistence: UserDefaultsGiftCardOfferPersistence(),
            subscriptionStatusProvider: subscriptionStatusProvider,
            purchaseHistoryProvider: StoreKitPurchaseHistoryProvider()
        )
    }()
    
    // MARK: - Vision & Dashboard
    
    lazy var visionService: VisionService = {
        VisionService(
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var profileDashboardService: ProfileDashboardService = {
        ProfileDashboardService(
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository,
            edgeRepository: repositoryRegistry.edgeRepository
        )
    }()

    lazy var leaderboardService: LeaderboardServiceProtocol = {
        let remote = LeaderboardService(
            friendRepository: repositoryRegistry.friendRepository,
            profileRepository: repositoryRegistry.profileRepository,
            habitRepository: repositoryRegistry.habitRepository
        )
        return SyncingLeaderboardRepository(remote: remote, cacheRegistry: cacheRegistry)
    }()

    // MARK: - Habit Core Services

    lazy var habitQueryService: HabitQueryServiceType = {
        RemoteHabitQueryService(
            feed: feedRepository,
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var habitFeedMapper: HabitFeedMapper = {
        HabitFeedMapper()
    }()

    lazy var habitFeedQueryService: HabitFeedQueryServiceType = {
        HabitFeedQueryService(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            mapper: habitFeedMapper,
            shieldRepository: shieldRepository
        )
    }()

    lazy var occurrenceService: OccurrenceServiceType = {
        OccurrenceService(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore
        )
    }()

    lazy var feedRepository: HabitFeedRepository = {
        HabitFeedRepositoryImpl(
            queryService: habitFeedQueryService,
            occurrenceService: occurrenceService
        )
    }()
    
    lazy var habitFacade: HabitFacadeProtocol = {
        HabitFacade(
            habitRepository: repositoryRegistry.habitRepository,
            feedRepository: feedRepository,
            queryService: habitQueryService,
            occurrenceService: occurrenceService,
            mutationService: habitMutationService,
            blockingCoordinator: blockingCoordinator,
            loginStreakService: loginStreakService,
            habitOrderStore: habitOrderStore,
            habitDraftService: habitDraftService,
            detailProgressService: RemoteHabitDetailProgressService(feed: feedRepository),
            disableState: repositoryRegistry.habitDisableStateRepository,
            authStore: _authStore,
            visionService: visionService,
            blockConfigService: blockConfigService
        )
    }()

    lazy var habitDraftService: HabitDraftService = {
        HabitDraftService(
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository
        )
    }()

    lazy var habitMutationService: HabitMutationService = {
        HabitMutationService(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            defaultVisionProvider: visionService,
            shieldRepository: shieldRepository
        )
    }()

    lazy var habitSystemEngine: HabitSystemEngineProtocol = {
        HabitSystemEngine(
            habitRepository: repositoryRegistry.habitRepository,
            shieldRepository: shieldRepository,
            sessionProvider: authStore,
            persistedTimerRepository: persistedTimerRepository
        )
    }()
    
    lazy var habitInspirationAvailabilityProvider: AIModelAvailabilityProviding = {
        SystemAIModelAvailabilityProvider()
    }()

    lazy var habitInspirationContextProvider: HabitInspirationContextProviding = {
        UserHabitContextProvider(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore
        )
    }()

    lazy var habitInspirationAIService: HabitInspirationGenerating = {
        AppleIntelligenceHabitInspirationService(contextProvider: habitInspirationContextProvider)
    }()

    lazy var habitInspirationStaticService: HabitInspirationGenerating = {
        StaticHabitInspirationService()
    }()
    
    // MARK: - Widgets

    lazy var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriting = {
        HabitWidgetSnapshotWriter(
            queryService: habitQueryService,
            sessionProvider: authStore,
            habitRepository: repositoryRegistry.habitRepository,
            habitOrderStore: habitOrderStore,
            shieldRepository: shieldRepository,
            subscriptionManager: subscriptionManager as! SubscriptionManager,
            disableState: repositoryRegistry.habitDisableStateRepository
        )
    }()

    lazy var habitWidgetActionProcessor: HabitWidgetActionProcessing = {
        HabitWidgetActionProcessor(
            occurrenceService: occurrenceService,
            sessionProvider: authStore,
            snapshotWriter: habitWidgetSnapshotWriter as! HabitWidgetSnapshotWriter
        )
    }()
    
    // MARK: - Blocking & System Services

    lazy var blockConfigService: HabitBlockConfigServiceProtocol = {
        HabitBlockConfigService(
            habitRepository: repositoryRegistry.habitRepository
        )
    }()
    
    lazy var deepLinkManager: DeepLinkManaging = {
        DeepLinkManager()
    }()

    lazy var focusOrchestrator: FocusServiceProtocol = {
        FocusOrchestrator()
    }()

    lazy var shieldRepository: ShieldRepositoryProtocol = {
        ShieldRepositoryImpl()
    }()

    lazy var persistedTimerRepository: PersistedTimerRepository = {
        PersistedTimerRepositoryImpl()
    }()

    lazy var blockingCoordinator: BlockingCoordinator = {
        BlockingCoordinatorImpl(
            habitRepository: repositoryRegistry.habitRepository,
            shieldRepository: shieldRepository,
            persistedTimerRepository: persistedTimerRepository,
            blockConfigService: blockConfigService,
            focusOrchestrator: focusOrchestrator
        )
    }()

    lazy var scheduleBlockingService: ScheduleBlockingService = {
        ScheduleBlockingServiceImpl(
            store: scheduleBlockingStore,
            habitRepository: repositoryRegistry.habitRepository,
            authStore: _authStore,
            shieldRepository: shieldRepository,
            focusOrchestrator: focusOrchestrator
        )
    }()

    lazy var timerRecoveryCoordinator: RecoverableTimerCoordinator = {
        let impl = RecoverableTimerCoordinatorImpl(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            persistedTimerRepository: persistedTimerRepository,
            shieldRepository: shieldRepository
        )
        return impl
    }()
    
    lazy var systemServicesBundle: SystemServicesBundle = {
        SystemServicesBundleImpl(
            blockingCoordinator: blockingCoordinator,
            scheduleBlockingService: scheduleBlockingService,
            timerRecoveryCoordinator: timerRecoveryCoordinator,
            shieldRepository: shieldRepository,
            persistedTimerRepository: persistedTimerRepository
        )
    }()

    // MARK: - ViewModel Factories

    lazy var habits: HabitViewModelFactory = {
        HabitFactory(
            habitFacade: habitFacade,
            systemServices: systemServicesBundle,
            giftCardOfferManager: giftCardOfferManager,
            subscriptionManager: subscriptionManager,
            authStore: authStore,
            progressStore: progressStore,
            inspirationAvailabilityProvider: habitInspirationAvailabilityProvider,
            inspirationAIService: habitInspirationAIService,
            inspirationStaticService: habitInspirationStaticService
        )
    }()

    lazy var auth: AuthViewModelFactory = {
        AuthFactory(
            authManager: authManager,
            authFlowManager: authFlowManager,
            profileManager: profileManager,
            keyboardDismisser: keyboardDismisser,
            contactsService: contactsService
        )
    }()

    lazy var profile: ProfileViewModelFactory = {
        ProfileFactory(
            authStore: authStore,
            profileService: profileService,
            dashboardService: profileDashboardService,
            loginStreakService: loginStreakService,
            friendsService: friendsService,
            avatarStore: avatarStore,
            contactsService: contactsService,
            leaderboardService: leaderboardService,
            habitStatsService: habitStatsService,
            habitQueryService: habitQueryService,
            profileManager: profileManager
        )
    }()

    lazy var settings: SettingsViewModelFactory = {
        SettingsFactory(
            authStore: authStore,
            profileManager: profileManager,
            authManager: authManager,
            notificationAuthorizationService: notificationAuthorizationService,
            urlOpener: urlOpener,
            imageCache: imageCache
        )
    }()

    lazy var paywall: PaywallViewModelFactory = {
        PaywallFactory(
            subscriptionManager: subscriptionManager as! SubscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider
        )
    }()

    lazy var visions: VisionViewModelFactory = {
        VisionFactory(visionService: visionService)
    }()

    var system: SystemServicesFactory { self }
}
        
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
    private lazy var _authFlowManager = AuthFlowManager(
        authStore: _authStore,
        persistence: UserDefaultsAuthPersistence(),
        profileStatusProvider: profileService,
        visionProvider: visionService,
        initialLastUserId: AuthSessionManager.lastAuthenticatedUserId()
    )
    private lazy var _giftCardOfferManager = GiftCardOfferManager(
        persistence: UserDefaultsGiftCardOfferPersistence(),
        subscriptionStatusProvider: subscriptionStatusProvider,
        purchaseHistoryProvider: StoreKitPurchaseHistoryProvider(),
        sessionProvider: _authStore
    )
    private lazy var _deepLinkManager = DeepLinkManager()
    
    /// Public protocol-conforming accessor
    var authStore: AuthStoreProtocol { _authStore }
    var observableAuthStore: AuthStore { _authStore }
    var observableAuthFlowManager: AuthFlowManager { _authFlowManager }
    var observableGiftCardOfferManager: GiftCardOfferManager { _giftCardOfferManager }
    var observableDeepLinkManager: DeepLinkManager { _deepLinkManager }
    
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
            pushService: pushNotificationService,
            syncTracker: syncTracker,
            subscriptionStatusProvider: subscriptionStatusProvider,
            analyticsService: analyticsService
        )
    }()

    // MARK: - System Services

    lazy var urlOpener: URLOpeningProtocol = {
        SystemURLOpener()
    }()

    lazy var keyboardDismisser: KeyboardDismissingProtocol = {
        SystemKeyboardDismisser()
    }()

    lazy var notificationAuthorizationService: NotificationAuthorizationProviding = {
        SystemNotificationAuthorizationService()
    }()

    lazy var remoteNotificationRegistrar: RemoteNotificationRegisteringProtocol = {
        SystemRemoteNotificationRegistrar()
    }()

    lazy var imageCache: ImageCaching = {
        ImageCache()
    }()
    
    lazy var avatarStore: AvatarStore = {
        AvatarStore()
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

    lazy var analyticsService: AnalyticsServiceProtocol? = {
        nil
    }()

    lazy var scheduleBlockingStore: ScheduleBlockingStore = {
        ScheduleBlockingStore(appGroup: appGroupManager)
    }()

    lazy var habitOrderStore: HabitOrderStoringProtocol = {
        HabitOrderStore()
    }()

    lazy var progressStore: any DayProgressStoreProtocol = {
        DayProgressStore()
    }()

    lazy var habitEventsBus: HabitEventsBusType = {
        HabitEventsBus()
    }()

    lazy var authResetSignal: AuthResetSignaling = {
        AuthResetSignal()
    }()

    lazy var subscriptionStatusProvider: SubscriptionStatusProviding = {
        RevenueCatSubscriptionStatusProvider()
    }()

    lazy var subscriptionStorefront: SubscriptionStorefrontProtocol = {
        RevenueCatSubscriptionStorefront(subscriptionStatusProvider: subscriptionStatusProvider)
    }()

    lazy var revenueCatCustomerInfoDelegate: RevenueCatCustomerInfoDelegate = {
        RevenueCatCustomerInfoDelegate(subscriptionStatusProvider: subscriptionStatusProvider)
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

    lazy var rewardCardPersistenceService: RewardCardPersistenceServiceProtocol = {
        RewardCardPersistenceService(
            repository: repositoryRegistry.rewardCardRepository,
            sessionProvider: authStore
        )
    }()
    
    // MARK: - Feature Services
    
    lazy var contactsService: ContactsServiceProtocol = {
        ContactsService()
    }()
    
    lazy var habitStatsService: HabitStatsServiceProtocol = {
        HabitStatsService(habitRepository: repositoryRegistry.habitRepository)
    }()

    lazy var habitMomentumSeedStore: HabitMomentumSeedStoreProtocol = {
        UserDefaultsHabitMomentumSeedStore()
    }()

    lazy var widgetSetupPresentationStore: WidgetSetupPresentationStoreType = {
        UserDefaultsWidgetSetupPresentationStore()
    }()

    lazy var hapticService: HapticServiceProtocol = {
        HapticService()
    }()

    lazy var soundPreferences: SoundPreferencesProtocol = {
        UserDefaultsSoundPreferences()
    }()

    lazy var soundService: SoundServiceProtocol = {
        SoundService(preferences: soundPreferences)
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
            imageCache: imageCache,
            avatarStore: avatarStore
        )
    }()

    lazy var friendsService: FriendsService = {
        FriendsService(
            friendRepository: repositoryRegistry.friendRepository,
            profileRepository: repositoryRegistry.profileRepository,
            habitRepository: repositoryRegistry.habitRepository,
            referralService: referralService,
            sessionProvider: authStore
        )
    }()

    lazy var referralService: ReferralService = {
        ReferralService(
            repository: repositoryRegistry.referralRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var userFacade: UserFacadeProtocol = {
        UserFacade(
            profileRepository: repositoryRegistry.profileRepository,
            profileService: profileService,
            profileManager: profileManager,
            profileDashboardService: profileDashboardService,
            friendsService: friendsService,
            leaderboardService: leaderboardService,
            avatarStore: avatarStore,
            referralService: referralService,
            loginStreakService: loginStreakService,
            habitStatsService: habitStatsService
        )
    }()

    lazy var visionFacade: VisionFacadeProtocol = {
        VisionFacade(
            repository: repositoryRegistry.visionRepository,
            service: visionService,
            manager: visionService
        )
    }()

    // MARK: - Auth & Subscription
    
    lazy var authFlowManager: AuthFlowManagerProtocol = {
        _authFlowManager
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
        _giftCardOfferManager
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

    lazy var habitQueryService: HabitQueryServiceProtocol = {
        RemoteHabitQueryService(
            feed: feedRepository,
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var habitFeedMapper: HabitFeedMapper = {
        HabitFeedMapper()
    }()

    lazy var habitFeedQueryService: HabitFeedQueryServiceProtocol = {
        HabitFeedQueryService(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            mapper: habitFeedMapper,
            shieldRepository: shieldRepository
        )
    }()

    lazy var occurrenceService: OccurrenceServiceProtocol = {
        OccurrenceService(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            shieldRepository: shieldRepository
        )
    }()

    lazy var feedRepository: HabitFeedRepositoryProtocol = {
        HabitFeedRepository(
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
            visionRepository: repositoryRegistry.visionRepository,
            healthLinkRepository: repositoryRegistry.habitHealthLinkRepository
        )
    }()

    lazy var habitHealthDataService: HabitHealthDataServiceProtocol = {
        HealthKitHabitHealthDataService()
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

    lazy var habitReflectionAvailabilityProvider: AIModelAvailabilityProviding = {
        SystemAIModelAvailabilityProvider()
    }()

    lazy var habitReflectionAIService: HabitReflectionGenerating = {
        AppleIntelligenceHabitReflectionService()
    }()

    lazy var habitReflectionStaticService: HabitReflectionGenerating = {
        StaticHabitReflectionService()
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

    lazy var habitInsightService: HabitInsightGenerating = {
        AppleIntelligenceHabitInsightService()
    }()

    lazy var habitInsightsService: HabitInsightsServiceProtocol = {
        RemoteHabitInsightsService(habitRepository: repositoryRegistry.habitRepository)
    }()
    
    // MARK: - Widgets

    lazy var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriting = {
        HabitWidgetSnapshotWriter(
            queryService: habitQueryService,
            sessionProvider: authStore,
            habitRepository: repositoryRegistry.habitRepository,
            habitOrderStore: habitOrderStore,
            shieldRepository: shieldRepository,
            subscriptionManager: subscriptionManager,
            disableState: repositoryRegistry.habitDisableStateRepository
        )
    }()

    lazy var habitWidgetActionProcessor: HabitWidgetActionProcessing = {
        HabitWidgetActionProcessor(
            occurrenceService: occurrenceService,
            sessionProvider: authStore,
            snapshotWriter: habitWidgetSnapshotWriter
        )
    }()
    
    // MARK: - Blocking & System Services

    lazy var blockConfigService: HabitBlockConfigServiceProtocol = {
        HabitBlockConfigService(
            habitRepository: repositoryRegistry.habitRepository
        )
    }()
    
    lazy var deepLinkManager: DeepLinkManaging = {
        _deepLinkManager
    }()

    lazy var focusOrchestrator: FocusServiceProtocol = {
        FocusOrchestrator()
    }()

    lazy var shieldRepository: ShieldRepositoryProtocol = {
        ShieldRepository()
    }()

    lazy var persistedTimerRepository: PersistedTimerRepositoryProtocol = {
        PersistedTimerRepository()
    }()

    lazy var blockingCoordinator: BlockingCoordinatorProtocol = {
        BlockingCoordinator(
            habitRepository: repositoryRegistry.habitRepository,
            shieldRepository: shieldRepository,
            persistedTimerRepository: persistedTimerRepository,
            blockConfigService: blockConfigService,
            focusOrchestrator: focusOrchestrator
        )
    }()

    lazy var scheduleBlockingService: ScheduleBlockingServiceProtocol = {
        ScheduleBlockingService(
            store: scheduleBlockingStore,
            habitRepository: repositoryRegistry.habitRepository,
            authStore: _authStore,
            shieldRepository: shieldRepository,
            focusOrchestrator: focusOrchestrator
        )
    }()

    lazy var timerRecoveryCoordinator: RecoverableTimerCoordinatorProtocol = {
        RecoverableTimerCoordinator(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            persistedTimerRepository: persistedTimerRepository,
            shieldRepository: shieldRepository
        )
    }()

    lazy var limitsBlockingService: LimitsBlockingService = {
        LimitsBlockingService(
            limitsRepository: repositoryRegistry.limitsRepository,
            unlockRequestRepository: repositoryRegistry.unlockRequestRepository,
            focusOrchestrator: focusOrchestrator,
            scheduleBlockingStore: scheduleBlockingStore,
            sessionProvider: authStore
        )
    }()

    lazy var screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol = {
        SystemScreenTimeAuthorizationService()
    }()

    lazy var liveActivityService: HabitLiveActivityManaging = {
        HabitLiveActivityService()
    }()
    
    lazy var systemServicesBundle: SystemServicesBundleProtocol = {
        SystemServicesBundle(
            blockingCoordinator: blockingCoordinator,
            scheduleBlockingService: scheduleBlockingService,
            timerRecoveryCoordinator: timerRecoveryCoordinator,
            shieldRepository: shieldRepository,
            persistedTimerRepository: persistedTimerRepository,
            screenTimeAuthorizationService: screenTimeAuthorizationService,
            liveActivityService: liveActivityService
        )
    }()

    // MARK: - ViewModel Factories

    lazy var habits: HabitViewModelFactory = {
        HabitFactory(
            habitFacade: habitFacade,
            systemServices: systemServicesBundle,
            giftCardOfferManager: giftCardOfferManager,
            subscriptionManager: subscriptionManager,
            analyticsService: analyticsService,
            authStore: authStore,
            keyboardDismisser: keyboardDismisser,
            progressStore: progressStore,
            soundService: soundService,
            reflectionRepository: repositoryRegistry.habitReflectionRepository,
            reflectionAvailabilityProvider: habitReflectionAvailabilityProvider,
            reflectionAIService: habitReflectionAIService,
            reflectionStaticService: habitReflectionStaticService,
            inspirationAvailabilityProvider: habitInspirationAvailabilityProvider,
            inspirationAIService: habitInspirationAIService,
            inspirationStaticService: habitInspirationStaticService,
            insightAvailabilityProvider: habitInspirationAvailabilityProvider,
            insightService: habitInsightService,
            insightsService: habitInsightsService,
            momentumSeedStore: habitMomentumSeedStore,
            rewardCardPersistenceService: rewardCardPersistenceService,
            healthLinkRepository: repositoryRegistry.habitHealthLinkRepository,
            healthDataService: habitHealthDataService,
            habitEventsBus: habitEventsBus,
            widgetSetupPresentationStore: widgetSetupPresentationStore
        )
    }()

    lazy var auth: AuthViewModelFactory = {
        AuthFactory(
            authManager: authManager,
            authFlowManager: authFlowManager,
            profileManager: profileManager,
            keyboardDismisser: keyboardDismisser,
            authStore: authStore,
            contactsService: contactsService,
            urlOpener: urlOpener,
            notificationAuthorizationService: notificationAuthorizationService,
            remoteNotificationRegistrar: remoteNotificationRegistrar,
            screenTimeAuthorizationService: screenTimeAuthorizationService
        )
    }()

    lazy var profile: ProfileViewModelFactory = {
        ProfileFactory(
            userFacade: userFacade,
            habitQueryService: habitQueryService,
            contactsService: contactsService,
            authStore: authStore,
            insightsService: habitInsightsService,
            rewardCardRepository: repositoryRegistry.rewardCardRepository,
            subscriptionManager: subscriptionManager,
            habitEventsBus: habitEventsBus
        )
    }()

    lazy var settings: SettingsViewModelFactory = {
        SettingsFactory(
            authStore: authStore,
            profileManager: profileManager,
            authManager: authManager,
            notificationAuthorizationService: notificationAuthorizationService,
            urlOpener: urlOpener,
            imageCache: imageCache,
            soundPreferences: soundPreferences,
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider,
            subscriptionStorefront: subscriptionStorefront,
            authResetSignal: authResetSignal
        )
    }()

    lazy var paywall: PaywallViewModelFactory = {
        PaywallFactory(
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider,
            subscriptionStorefront: subscriptionStorefront,
            analyticsService: analyticsService
        )
    }()

    lazy var visions: VisionViewModelFactory = {
        VisionFactory(
            visionFacade: visionFacade,
            subscriptionManager: subscriptionManager,
            keyboardDismisser: keyboardDismisser,
            habitEventsBus: habitEventsBus
        )
    }()

    lazy var limitsService: LimitsServiceProtocol = {
        LimitsService(
            limitsRepository: repositoryRegistry.limitsRepository,
            unlockRequestRepository: repositoryRegistry.unlockRequestRepository,
            profileRepository: repositoryRegistry.profileRepository,
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore
        )
    }()

    lazy var limits: LimitsViewModelFactory = {
        LimitsFactory(limitsService: limitsService, blockingService: limitsBlockingService)
    }()

    var system: SystemServicesFactory { self }
}
        

import Foundation
import Supabase
import SwiftUI

/// Central composition root for the application.
/// 
/// This class owns all core dependencies and wires them together at app launch.
/// It acts purely as a factory for services and view models.
@MainActor
final class AppContainer: AppContainerProtocol {
    
    // MARK: - Core Infrastructure
    
    let config: AppConfigProtocol
    
    /// Supabase client and realtime hub
    let clientProvider: SupabaseClientProvider
    
    /// Auth state management
    let authStore: AuthStore
    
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
        self.authStore = authStore ?? AuthStore()
    }

    // MARK: - Auth Services

    lazy var authManager: AuthSessionManager = {
        AuthSessionManager(
            client: clientProvider.client,
            store: authStore,
            profileService: profileService,
            appleSignInService: AppleSignInService(),
            config: config
        )
    }()

    lazy var pushNotificationService: PushNotificationService = {
        PushNotificationService(client: clientProvider.client)
    }()
    
    lazy var authCoordinator: AuthCoordinator = {
        AuthCoordinator(
            authStore: authStore,
            avatarStore: avatarStore,
            pushService: pushNotificationService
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
        ImageCache.shared
    }()

    lazy var habitOrderStore: HabitOrderStoring = {
        HabitOrderStore()
    }()

    lazy var subscriptionStatusProvider: SubscriptionStatusProviding = {
        SuperwallSubscriptionStatusProvider()
    }()
    
    // MARK: - Repositories
    
    lazy var repositoryRegistry: RepositoryRegistry = {
        RepositoryRegistry(client: clientProvider.client)
    }()
    
    // MARK: - Convenience Accessors
    
    var client: SupabaseClient { clientProvider.client }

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
            store: authStore,
            service: profileService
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
        AvatarStore.shared
    }()

    // MARK: - Auth & Subscription
    
    lazy var authFlowManager: AuthFlowManager = {
        AuthFlowManager(
            authStore: authStore,
            profileStatusProvider: profileService,
            visionProvider: visionService
        )
    }()
    
    lazy var loginStreakService: AuthLoginStreakService = {
        AuthLoginStreakService(
            habitRepository: repositoryRegistry.habitRepository,
            profileRepository: repositoryRegistry.profileRepository,
            sessionProvider: authStore
        )
    }()
    
    lazy var subscriptionManager: SubscriptionManager = {
        SubscriptionManager(
            visionRepository: repositoryRegistry.visionRepository,
            profileRepository: repositoryRegistry.profileRepository,
            habitRepository: repositoryRegistry.habitRepository,
            authStore: authStore,
            subscriptionStatusProvider: subscriptionStatusProvider
        )
    }()
    
    lazy var giftCardOfferManager: GiftCardOfferManager = {
        GiftCardOfferManager(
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
        return SyncingLeaderboardRepository(remote: remote)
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
            authStore: authStore,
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

    lazy var habitSystemEngine: HabitSystemEngine = {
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

    lazy var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriter = {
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

    lazy var habitWidgetActionProcessor: HabitWidgetActionProcessor = {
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
    
    lazy var deepLinkManager: DeepLinkManager = {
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
            habitRepository: repositoryRegistry.habitRepository,
            authStore: authStore,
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

    private(set) lazy var habitFactory: HabitViewModelFactory = {
        HabitFactory(
            habitFacade: habitFacade,
            habitMutationService: habitMutationService,
            habitDraftService: habitDraftService,
            systemServices: systemServicesBundle,
            giftCardOfferManager: giftCardOfferManager,
            subscriptionManager: subscriptionManager,
            authStore: authStore,
            inspirationAvailabilityProvider: habitInspirationAvailabilityProvider,
            inspirationAIService: habitInspirationAIService,
            inspirationStaticService: habitInspirationStaticService
        )
    }()

    private(set) lazy var authFactory: AuthViewModelFactory = {
        AuthFactory(
            authManager: authManager,
            authFlowManager: authFlowManager,
            profileManager: profileManager,
            keyboardDismisser: keyboardDismisser,
            contactsService: contactsService
        )
    }()

    private(set) lazy var profileFactory: ProfileViewModelFactory = {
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

    private(set) lazy var settingsFactory: SettingsViewModelFactory = {
        SettingsFactory(
            authStore: authStore,
            profileManager: profileManager,
            authManager: authManager,
            notificationAuthorizationService: notificationAuthorizationService,
            urlOpener: urlOpener,
            imageCache: imageCache
        )
    }()

    private(set) lazy var paywallFactory: PaywallViewModelFactory = {
        PaywallFactory(
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider
        )
    }()

    private(set) lazy var visionFactory: VisionViewModelFactory = {
        VisionFactory(visionService: visionService)
    }()

    // MARK: - HabitViewModelFactory Delegation

    func makeHabitsViewModel() -> HabitsViewModel {
        habitFactory.makeHabitsViewModel()
    }

    func makeHabitInspirationViewModel() -> HabitInspirationViewModel {
        habitFactory.makeHabitInspirationViewModel()
    }

    func makeHabitDetailViewModel(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date = Date()) -> HabitDetailViewModel {
        habitFactory.makeHabitDetailViewModel(habitId: habitId, kind: kind, date: date)
    }

    func makeHabitDetailViewModel(item: HabitInstance, date: Date = Date()) -> HabitDetailViewModel {
        habitFactory.makeHabitDetailViewModel(item: item, date: date)
    }

    func makeHabitCreationViewModel(initial: HabitDraft? = nil) -> HabitCreationViewModel {
        habitFactory.makeHabitCreationViewModel(initial: initial)
    }

    // MARK: - AuthViewModelFactory Delegation

    func makeAuthViewModel() -> AuthViewModel {
        authFactory.makeAuthViewModel()
    }

    func makeOnboardingAddFriendsViewModel() -> AuthAddFriendsViewModel {
        authFactory.makeOnboardingAddFriendsViewModel()
    }

    // MARK: - ProfileViewModelFactory Delegation

    func makeProfileViewModel() -> ProfileViewModel {
        profileFactory.makeProfileViewModel()
    }

    func makeFriendsViewModel() -> FriendsViewModel {
        profileFactory.makeFriendsViewModel()
    }

    func makeLeaderboardViewModel() -> LeaderboardViewModel {
        profileFactory.makeLeaderboardViewModel()
    }

    func makePublicProfileViewModel(userId: UUID, prefill: PublicProfilePrefill? = nil) -> PublicProfileViewModel {
        profileFactory.makePublicProfileViewModel(userId: userId, prefill: prefill)
    }

    func makeStreakDetailViewModel(streakCount: Int) -> StreakDetailViewModel {
        profileFactory.makeStreakDetailViewModel(streakCount: streakCount)
    }

    // MARK: - SettingsViewModelFactory Delegation

    func makeSettingsViewModel() -> SettingsViewModel {
        settingsFactory.makeSettingsViewModel()
    }

    // MARK: - PaywallViewModelFactory Delegation

    func makePaywallViewModel() -> PaywallViewModel {
        paywallFactory.makePaywallViewModel()
    }

    // MARK: - VisionViewModelFactory Delegation

    func makeVisionPickerViewModel(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        userId: UUID?
    ) -> VisionPickerViewModel {
        visionFactory.makeVisionPickerViewModel(
            mode: mode,
            initialName: initialName,
            initialEmoji: initialEmoji,
            userId: userId
                )
            }
        }
        
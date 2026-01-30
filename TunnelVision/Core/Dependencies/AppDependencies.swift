import Foundation
import Supabase
import SwiftUI

@MainActor
enum AppDependenciesRegistry {
    static var shared: AppDependencies?
    static var missingEnvCount: Int = 0
    static var isEnvironmentReady: Bool = false
    static var hasInjectedEnvironment: Bool = false

    static func markEnvironmentReady() {
        isEnvironmentReady = true
    }

    static func logMissingEnvironment() {
        #if DEBUG
        missingEnvCount += 1
        guard missingEnvCount <= 3 else { return }
        print("⚠️ AppDependencies missing from environment; falling back to registry instance. count=\(missingEnvCount)")
        let stack = Thread.callStackSymbols.prefix(12).joined(separator: "\n")
        print("⚠️ AppDependencies missing stack:\n\(stack)")
        #endif
    }
}

/// Central composition root for the application.
/// 
/// This class owns all core dependencies and wires them together at app launch.
/// It replaces scattered singleton usages with explicit dependency injection.
///
/// ## Usage
/// - Created once in TunnelVisionApp
/// - Injected via SwiftUI Environment
/// - ViewModels receive dependencies via init parameters or Environment
///
/// ## Architecture
/// ```
/// AppDependencies (composition root)
/// ├── SupabaseClientProvider (client + realtime)
/// ├── AuthStore (auth state)
/// ├── RepositoryRegistry (data access)
/// └── Feature Services (business logic)
/// ```
@MainActor
final class AppDependencies {
    
    // MARK: - Core Infrastructure
    
    /// Supabase client and realtime hub
    let clientProvider: SupabaseClientProvider
    
    /// Auth state management
    let authStore: AuthStore
    
    /// Auth session manager
    lazy var authManager: AuthSessionManager = {
        AuthSessionManager(
            client: clientProvider.client,
            store: authStore,
            profileService: profileService,
            appleSignInService: AppleSignInService()
        )
    }()

    /// Service for handling push device tokens
    lazy var pushNotificationService: PushNotificationService = {
        PushNotificationService(client: clientProvider.client)
    }()
    
    /// Auth coordinator (handles auth flow state)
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
    
    /// Repository registry for data access
    lazy var repositoryRegistry: RepositoryRegistry = {
        RepositoryRegistry(client: clientProvider.client)
    }()
    
    // MARK: - Convenience Accessors
    
    var client: SupabaseClient { clientProvider.client }
    // MARK: - Feature Services
    
    lazy var contactsService: ContactsServiceProtocol = {
        ContactsService()
    }()
    
    lazy var analyticsService: AnalyticsService = {
        AnalyticsService(habitRepository: repositoryRegistry.habitRepository)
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
        GiftCardOfferManager(subscriptionStatusProvider: subscriptionStatusProvider)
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
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            avatarStore: avatarStore
        )
        return SyncingLeaderboardRepository(remote: remote)
    }()

    // MARK: - Habit Core Services

    lazy var habitServices: HabitServices = {
        HabitServices.live(deps: self)
    }()
    
    lazy var habitQueryService: HabitQueryService = {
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
            autoStartService: habitScheduleAutoStartService,
            mapper: habitFeedMapper,
            shieldRepository: shieldRepository
        )
    }()

    lazy var habitOccurrenceMutationService: HabitOccurrenceMutationServiceType & OccurrenceServiceType = {
        HabitOccurrenceMutationService(
            habitRepository: repositoryRegistry.habitRepository,
            edgeRepository: repositoryRegistry.edgeRepository,
            sessionProvider: authStore
        )
    }()

    lazy var feedRepository: HabitFeedRepository = {
        HabitFeedRepositoryImpl(
            queryService: habitFeedQueryService,
            mutationService: habitOccurrenceMutationService
        )
    }()
    
    lazy var habitFacade: HabitFacadeProtocol = {
        HabitFacade(
            habitRepository: repositoryRegistry.habitRepository,
            feedRepository: feedRepository,
            queryService: habitQueryService,
            occurrenceService: QueuedOccurrenceService(
                base: habitOccurrenceMutationService,
                queue: offlineMutationQueue
            ),
            mutationService: habitMutationService,
            blockingCoordinator: blockingCoordinator,
            retroactiveCompletionService: retroactiveCompletionService,
            loginStreakService: loginStreakService,
            habitOrderStore: habitOrderStore,
            habitDraftService: habitDraftService,
            detailProgressService: RemoteHabitDetailProgressService(feed: feedRepository),
            authStore: authStore
        )
    }()

    // MARK: - Habit Features (Drafts, AI, Outbox)

    lazy var offlineMutationQueue: OfflineMutationQueue = {
        OfflineMutationQueue(
            habitRepository: repositoryRegistry.habitRepository,
            edgeRepository: repositoryRegistry.edgeRepository,
            sessionProvider: authStore
        )
    }()

    lazy var habitOutboxQueue: HabitOutboxQueue = {
        HabitOutboxQueue(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            defaultVisionProvider: visionService,
            draftCache: habitDraftCache,
            shieldRepository: shieldRepository
        )
    }()

    lazy var habitDraftCache: HabitDraftCache = {
        HabitDraftCache()
    }()

    lazy var habitDraftService: HabitDraftService = {
        HabitDraftService(
            habitRepository: repositoryRegistry.habitRepository,
            visionRepository: repositoryRegistry.visionRepository,
            cache: habitDraftCache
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

    lazy var habitMutationService: HabitMutationService = {
        HabitMutationService(
            habitRepository: repositoryRegistry.habitRepository,
            sessionProvider: authStore,
            defaultVisionProvider: visionService,
            draftCache: habitDraftCache,
            shieldRepository: shieldRepository,
            outbox: habitOutboxQueue
        )
    }()
    
    // MARK: - Widgets

    lazy var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriter = {
        HabitWidgetSnapshotWriter(
            queryService: habitServices.queryService,
            sessionProvider: authStore,
            habitRepository: repositoryRegistry.habitRepository,
            habitOrderStore: habitOrderStore,
            shieldRepository: shieldRepository,
            subscriptionManager: subscriptionManager
        )
    }()

    lazy var habitWidgetActionProcessor: HabitWidgetActionProcessor = {
        HabitWidgetActionProcessor(
            occurrenceService: habitServices.occurrenceService,
            sessionProvider: authStore,
            snapshotWriter: habitWidgetSnapshotWriter
        )
    }()
    
    // MARK: - Blocking & System Services

    lazy var blockConfigService: HabitBlockConfigService = {
        HabitBlockConfigService(
            habitRepository: repositoryRegistry.habitRepository
        )
    }()
    
    lazy var deepLinkManager: DeepLinkManager = {
        DeepLinkManager()
    }()

    lazy var focusOrchestrator: FocusOrchestrator = {
        FocusOrchestrator()
    }()

    lazy var shieldRepository: ShieldRepository = {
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
    
    lazy var habitScheduleAutoStartService: HabitScheduleAutoStartService = {
        HabitScheduleAutoStartService(
            habitRepository: repositoryRegistry.habitRepository,
            shieldRepository: shieldRepository
        )
    }()

    lazy var retroactiveCompletionService: RetroactiveCompletionService = {
        RetroactiveCompletionService(
            sessionProvider: authStore,
            habitRepository: repositoryRegistry.habitRepository,
            shieldRepository: shieldRepository,
            persistedTimerRepository: persistedTimerRepository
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

    func makeHabitInspirationViewModel() -> HabitInspirationViewModel {
        HabitInspirationViewModel(
            availabilityProvider: habitInspirationAvailabilityProvider,
            aiGenerator: habitInspirationAIService,
            staticGenerator: habitInspirationStaticService
        )
    }
    
    // MARK: - Init
    
    /// Creates the composition root with all dependencies.
    /// 
    /// - Parameters:
    ///   - clientProvider: Custom client provider (for testing)
    ///   - authStore: Custom auth store (for testing)
    init(
        clientProvider: SupabaseClientProvider? = nil,
        authStore: AuthStore? = nil
    ) {
        self.clientProvider = clientProvider ?? SupabaseClientProvider.shared
        self.authStore = authStore ?? AuthStore()
        
        // Configure URLCache on background thread
        DispatchQueue.global(qos: .utility).async {
            let memoryCapacity = 100 * 1024 * 1024 // 100 MB
            let diskCapacity = 500 * 1024 * 1024   // 500 MB
            let cache = URLCache(
                memoryCapacity: memoryCapacity,
                diskCapacity: diskCapacity,
                diskPath: "tunnelvision_urlcache"
            )
            DispatchQueue.main.async {
                URLCache.shared = cache
            }
        }
        
        // Trigger lazy init of auth coordinator to start observation
        _ = authCoordinator
        // Ensure profile manager is initialized to observe session events
        _ = profileManager
        
        // Configure singletons with dependencies
        deepLinkManager.configure(shieldRepository: shieldRepository)
        
        if let recoveryImpl = timerRecoveryCoordinator as? RecoverableTimerCoordinatorImpl {
            recoveryImpl.configure(blockingCoordinator: blockingCoordinator)
        }
        
        // Bootstrap auth
        Task { [weak self] in
            guard let self else { return }
            self.authManager.bootstrapSession()
        }

    }
}

// MARK: - Environment Key

private struct AppDependenciesKey: EnvironmentKey {
    static let defaultValue: AppDependencies? = nil
}

extension EnvironmentValues {
    @MainActor
    var appDependencies: AppDependencies {
        get {
            if let deps = self[AppDependenciesKey.self] {
                return deps
            }
            if let shared = AppDependenciesRegistry.shared {
                if AppDependenciesRegistry.isEnvironmentReady && AppDependenciesRegistry.hasInjectedEnvironment {
                    AppDependenciesRegistry.logMissingEnvironment()
                }
                return shared
            }
            fatalError("AppDependencies must be injected via .withAppDependencies(_:).")
        }
        set {
            AppDependenciesRegistry.hasInjectedEnvironment = true
            self[AppDependenciesKey.self] = newValue
        }
    }
}

// MARK: - Convenience Extensions for Views

extension View {
    /// Injects app dependencies into the environment.
    @MainActor
    func withAppDependencies(_ dependencies: AppDependencies) -> some View {
        self.environment(\.appDependencies, dependencies)
            .environment(dependencies.authStore)
            .environment(dependencies.authFlowManager)
            .environment(dependencies.subscriptionManager)
            .environment(dependencies.giftCardOfferManager)
            .environment(dependencies.deepLinkManager)
    }
}

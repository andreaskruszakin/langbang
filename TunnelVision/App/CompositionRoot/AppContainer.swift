import Foundation
import Supabase
import SwiftUI

@MainActor
enum AppContainerRegistry {
    static var shared: AppContainer?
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
        print("⚠️ AppContainer missing from environment; falling back to registry instance. count=\(missingEnvCount)")
        let stack = Thread.callStackSymbols.prefix(12).joined(separator: "\n")
        print("⚠️ AppContainer missing stack:\n\(stack)")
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
/// AppContainer (composition root)
/// ├── SupabaseClientProvider (client + realtime)
/// ├── AuthStore (auth state)
/// ├── RepositoryRegistry (data access)
/// └── Feature Services (business logic)
/// ```
@MainActor
final class AppContainer {
    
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
            authStore: authStore,
            visionService: visionService,
            blockConfigService: blockConfigService
        )
    }()

    // MARK: - Habit Core Services (Refactored to Core/Services/Habit)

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
            subscriptionManager: subscriptionManager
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

    func makeHabitsViewModel() -> HabitsViewModel {
        HabitsViewModel(
            habitFacade: habitFacade,
            systemServices: systemServicesBundle,
            giftCardManager: giftCardOfferManager,
            subscriptionManager: subscriptionManager,
            sessionProvider: authStore
        )
    }

    func makeHabitInspirationViewModel() -> HabitInspirationViewModel {
        HabitInspirationViewModel(
            availabilityProvider: habitInspirationAvailabilityProvider,
            aiGenerator: habitInspirationAIService,
            staticGenerator: habitInspirationStaticService
        )
    }

    func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            authStore: authStore,
            profileManager: profileManager,
            authSignOutProvider: authManager,
            notificationAuthorizationService: notificationAuthorizationService,
            urlOpener: urlOpener,
            imageCache: imageCache
        )
    }

    func makeHabitDetailViewModel(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date = Date()) -> HabitDetailViewModel {
        HabitDetailViewModel(
            habitId: habitId,
            kind: kind,
            date: date,
            habitFacade: habitFacade,
            systemServices: systemServicesBundle,
            giftCardManager: giftCardOfferManager
        )
    }

    func makeHabitDetailViewModel(item: HabitInstance, date: Date = Date()) -> HabitDetailViewModel {
        let kind: HabitDetailViewModel.HabitKind = {
            switch item.type {
            case .schedule: return .schedule
            case .timer: return .timer
            case .track: return .track
            }
        }()
        let initialData = HabitDetailViewModel.InitialData(from: item)
        return HabitDetailViewModel(
            habitId: item.id,
            kind: kind,
            date: date,
            initialData: initialData,
            habitFacade: habitFacade,
            systemServices: systemServicesBundle,
            giftCardManager: giftCardOfferManager
        )
    }

    func makeHabitCreationViewModel(initial: HabitDraft? = nil) -> HabitCreationViewModel {
        HabitCreationViewModel(
            habitFacade: habitFacade,
            initial: initial ?? HabitDraft()
        )
    }

    func makeAuthViewModel() -> AuthViewModel {
        AuthViewModel(
            authManager: authManager,
            authFlowManager: authFlowManager,
            profileManager: profileManager,
            keyboardDismisser: keyboardDismisser
        )
    }

    func makeOnboardingAddFriendsViewModel() -> AuthAddFriendsViewModel {
        AuthAddFriendsViewModel(
            contactsService: contactsService
        )
    }

    func makePaywallViewModel() -> PaywallViewModel {
        PaywallViewModel(
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider
        )
    }

    func makeVisionPickerViewModel(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        userId: UUID?
    ) -> VisionPickerViewModel {
        VisionPickerViewModel(
            mode: mode,
            initialName: initialName,
            initialEmoji: initialEmoji,
            userId: userId,
            service: visionService
        )
    }


    func makeProfileViewModel() -> ProfileViewModel {
        ProfileViewModel(
            authStore: authStore,
            profileService: profileService,
            dashboardService: profileDashboardService,
            loginStreakService: loginStreakService
        )
    }

    func makeFriendsViewModel() -> FriendsViewModel {
        FriendsViewModel(
            friendsService: friendsService,
            avatarStore: avatarStore,
            contactsService: contactsService
        )
    }

    func makeLeaderboardViewModel() -> LeaderboardViewModel {
        LeaderboardViewModel(
            service: leaderboardService,
            authStore: authStore,
            avatarStore: avatarStore
        )
    }

    func makePublicProfileViewModel(userId: UUID, prefill: PublicProfilePrefill? = nil) -> PublicProfileViewModel {
        PublicProfileViewModel(
            userId: userId,
            authStore: authStore,
            profileService: profileService,
            friendsService: friendsService,
            habitStats: habitStatsService,
            avatarStore: avatarStore,
            dashboardService: profileDashboardService,
            prefill: prefill
        )
    }

    func makeStreakDetailViewModel(streakCount: Int) -> StreakDetailViewModel {
        StreakDetailViewModel(
            streakCount: streakCount,
            queryService: habitQueryService,
            loginStreakService: loginStreakService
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
        self.clientProvider = clientProvider ?? SupabaseClientProvider(
            supabaseURL: SupabaseConfig.url,
            supabaseKey: SupabaseConfig.anonKey
        )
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

private struct AppContainerKey: EnvironmentKey {
    static let defaultValue: AppContainer? = nil
}

extension EnvironmentValues {
    @MainActor
    var appDependencies: AppContainer {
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
    func withAppContainer(_ dependencies: AppContainer) -> some View {
        self.environment(\.appDependencies, dependencies)
            .environment(dependencies.authStore)
            .environment(dependencies.authFlowManager)
            .environment(dependencies.subscriptionManager)
            .environment(dependencies.giftCardOfferManager)
            .environment(dependencies.deepLinkManager)
    }
}

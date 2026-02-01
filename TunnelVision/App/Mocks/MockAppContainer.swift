import Foundation
import SwiftUI
import Supabase

@MainActor
final class MockAppContainer: AppContainerProtocol {
    let config: AppConfigProtocol
    let authStore: AuthStore
    
    // Lazy vars to simulate real AppContainer structure
    lazy var authManager: AuthSessionManager = { fatalError() }()
    lazy var authFlowManager: AuthFlowManager = { fatalError() }()
    lazy var subscriptionManager: SubscriptionManager = { fatalError() }()
    lazy var giftCardOfferManager: GiftCardOfferManager = { fatalError() }()
    lazy var deepLinkManager: DeepLinkManager = { DeepLinkManager() }()
    
    var client: SupabaseClient { fatalError() }
    lazy var authCoordinator: AuthCoordinator = { fatalError() }()
    var focusOrchestrator: FocusServiceProtocol = FocusOrchestrator()
    lazy var habitWidgetActionProcessor: HabitWidgetActionProcessor = { fatalError() }()
    lazy var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriter = { fatalError() }()
    lazy var scheduleBlockingService: ScheduleBlockingService = { fatalError() }()
    lazy var timerRecoveryCoordinator: RecoverableTimerCoordinator = { fatalError() }()
    lazy var habitSystemEngine: HabitSystemEngine = { fatalError() }()
    lazy var loginStreakService: AuthLoginStreakService = { fatalError() }()
    var shieldRepository: ShieldRepositoryProtocol = ShieldRepositoryImpl()
    lazy var blockingCoordinator: BlockingCoordinator = { fatalError() }()
    lazy var habitMutationService: HabitMutationService = { fatalError() }()
    lazy var habitDraftService: HabitDraftService = { fatalError() }()
    lazy var pushNotificationService: PushNotificationService = { fatalError() }()
    lazy var systemServicesBundle: SystemServicesBundle = { fatalError() }()

    // System Services
    var urlOpener: URLOpening { fatalError() }
    var imageCache: ImageCaching { fatalError() }
    var notificationAuthorizationService: NotificationAuthorizationProviding { SystemNotificationAuthorizationService() }
    var keyboardDismisser: KeyboardDismissing { fatalError() }
    var subscriptionStatusProvider: SubscriptionStatusProviding { fatalError() }
    var habitInspirationAvailabilityProvider: AIModelAvailabilityProviding { fatalError() }
    var habitInspirationAIService: HabitInspirationGenerating { fatalError() }
    var habitInspirationStaticService: HabitInspirationGenerating { fatalError() }
    var remoteNotificationRegistrar: RemoteNotificationRegistering { fatalError() }
    
    // Feature Services
    var contactsService: ContactsServiceProtocol { fatalError() }
    var habitStatsService: HabitStatsServiceProtocol { fatalError() }
    var hapticService: HapticServiceProtocol { fatalError() }
    lazy var visionService: VisionService = { fatalError() }()
    lazy var friendsService: FriendsService = { fatalError() }()
    var leaderboardService: LeaderboardServiceProtocol { fatalError() }
    lazy var habitFacade: HabitFacadeProtocol = { fatalError() }()
    lazy var profileDashboardService: ProfileDashboardService = { fatalError() }()
    
    // User & Profile
    lazy var profileService: ProfileService = { fatalError() }()
    lazy var profileManager: ProfileManager = { fatalError() }()
    var avatarStore: AvatarStore { AvatarStore.shared }

    init() {
        self.config = MockConfig()
        self.authStore = AuthStore()
    }

    // Mock implementations of factories
    func makeHabitsViewModel() -> HabitsViewModel { fatalError() }
    func makeHabitInspirationViewModel() -> HabitInspirationViewModel { fatalError() }
    func makeSettingsViewModel() -> SettingsViewModel { fatalError() }
    func makeHabitDetailViewModel(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date) -> HabitDetailViewModel { fatalError() }
    func makeHabitDetailViewModel(item: HabitInstance, date: Date) -> HabitDetailViewModel { fatalError() }
    func makeHabitCreationViewModel(initial: HabitDraft?) -> HabitCreationViewModel { fatalError() }
    func makeAuthViewModel() -> AuthViewModel { fatalError() }
    func makeOnboardingAddFriendsViewModel() -> AuthAddFriendsViewModel { fatalError() }
    func makePaywallViewModel() -> PaywallViewModel { fatalError() }
    func makeVisionPickerViewModel(mode: VisionPickerViewModel.Mode, initialName: String, initialEmoji: String, userId: UUID?) -> VisionPickerViewModel { fatalError() }
    func makeProfileViewModel() -> ProfileViewModel { fatalError() }
    func makeFriendsViewModel() -> FriendsViewModel { fatalError() }
    func makeLeaderboardViewModel() -> LeaderboardViewModel { fatalError() }
    func makePublicProfileViewModel(userId: UUID, prefill: PublicProfilePrefill?) -> PublicProfileViewModel { fatalError() }
    func makeStreakDetailViewModel(streakCount: Int) -> StreakDetailViewModel { fatalError() }
}

private struct MockConfig: AppConfigProtocol {
    var supabaseURL: URL = URL(string: "https://mock.supabase.co")!
    var supabaseAnonKey: String = "mock-key"
    var superwallAPIKey: String = "mock-superwall"
    var urlCacheMemoryCapacity: Int = 0
    var urlCacheDiskCapacity: Int = 0
    var enableSuperwallInDebug: Bool = false
    var resetPasswordRedirectURL: URL? = nil
}

import Foundation
import SwiftUI
import Supabase

@MainActor
final class MockAppContainer: AppContainerProtocol,
    HabitViewModelFactory,
    AuthViewModelFactory,
    ProfileViewModelFactory,
    SettingsViewModelFactory,
    PaywallViewModelFactory,
    VisionViewModelFactory,
    SystemServicesFactory {
    
    let config: AppConfigProtocol
    var authStore: AuthStoreProtocol { _authStore }
    private let _authStore: AuthStore
    var authFlowManager: AuthFlowManagerProtocol { _authFlowManager }
    private let _authFlowManager: AuthFlowManager
    
    // MARK: - PresentationDependencyFactory
    lazy var pushNotificationService: PushNotificationServiceProtocol = { fatalError() }()
    lazy var systemServicesBundle: SystemServicesBundle = { fatalError() }()
    var progressStore: any DayProgressStoreProtocol = DayProgressStore()

    // System Services
    var urlOpener: URLOpening { fatalError() }
    var imageCache: ImageCaching { fatalError() }
    var notificationAuthorizationService: NotificationAuthorizationProviding { SystemNotificationAuthorizationService() }
    var keyboardDismisser: KeyboardDismissing { fatalError() }
    var subscriptionStatusProvider: SubscriptionStatusProviding { fatalError() }
    var remoteNotificationRegistrar: RemoteNotificationRegistering { fatalError() }
    
    // Feature Services (via PresentationDependencyFactory)
    var contactsService: ContactsServiceProtocol { fatalError() }
    var habitStatsService: HabitStatsServiceProtocol { fatalError() }
    var hapticService: HapticServiceProtocol { fatalError() }
    var leaderboardService: LeaderboardServiceProtocol { fatalError() }
    lazy var habitFacade: HabitFacadeProtocol = { fatalError() }()
    
    // User & Profile
    var profileManager: ProfileManagerProtocol { fatalError() }
    var friendsService: FriendsServiceProtocol { fatalError() }
    var avatarStore: AvatarStore = AvatarStore()
    
    // ProfileViewModelFactory requirements
    var profileManagerService: ProfileManagerProtocol { profileManager }
    var friendsServiceProtocol: FriendsServiceProtocol { friendsService }
    var avatarStoreProtocol: AvatarStoreProtocol { avatarStore }
    
    // VisionViewModelFactory requirements
    var visionService: VisionServiceProtocol { fatalError() }
    
    // System Services (Required for environment injection in withAppContainer)
    var subscriptionManager: SubscriptionManagerProtocol { fatalError() }
    var giftCardOfferManager: GiftCardOfferManaging { fatalError() }
    var deepLinkManager: DeepLinkManaging { fatalError() }
    var authManager: AuthManagerProtocol { fatalError() }
    var authCoordinator: AuthCoordinating { fatalError() }
    var focusOrchestrator: FocusServiceProtocol { fatalError() }
    var habitWidgetActionProcessor: HabitWidgetActionProcessing { fatalError() }
    var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriting { fatalError() }
    var scheduleBlockingService: ScheduleBlockingService { fatalError() }
    var timerRecoveryCoordinator: RecoverableTimerCoordinator { fatalError() }
    var habitSystemEngine: HabitSystemEngineProtocol { fatalError() }
    var loginStreakService: AuthLoginStreakServiceProtocol { fatalError() }
    var shieldRepository: ShieldRepositoryProtocol { fatalError() }
    var blockingCoordinator: BlockingCoordinator { fatalError() }
    
    // MARK: - Factory Properties
    var auth: AuthViewModelFactory { self }
    var habits: HabitViewModelFactory { self }
    var profile: ProfileViewModelFactory { self }
    var settings: SettingsViewModelFactory { self }
    var paywall: PaywallViewModelFactory { self }
    var visions: VisionViewModelFactory { self }
    var system: SystemServicesFactory { self }

    init() {
        self.config = MockConfig()
        let store = AuthStore()
        self._authStore = store
        self._authFlowManager = AuthFlowManager(
            authStore: store,
            persistence: UserDefaultsAuthPersistence(),
            profileStatusProvider: MockProfileStatusProvider(),
            visionProvider: MockVisionProvider()
        )
    }

    // Mock implementations of factories
    func makeHabitsViewModel() -> HabitsViewModel { fatalError() }
    func makeHabitInspirationViewModel() -> HabitInspirationViewModel { fatalError() }
    func makeSettingsViewModel() -> SettingsViewModel { fatalError() }
    func makeHabitDetailViewModel(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date) -> HabitDetailViewModel { fatalError() }
    func makeHabitDetailViewModel(item: HabitInstance, date: Date) -> HabitDetailViewModel { fatalError() }
    func makeHabitCreationViewModel(initial: HabitDraft?) -> HabitCreationViewModel { fatalError() }
    func makeHabitCreationViewModel(habitId: UUID) async throws -> HabitCreationViewModel { fatalError() }
    func deleteHabit(id: UUID) async throws { fatalError() }
    func fetchHabitKind(id: UUID) async throws -> HabitDetailViewModel.HabitKind { fatalError() }
    func loadHabitDraft(id: UUID) async throws -> HabitDraft { fatalError() }
    func makeHabitSelectionViewModel() -> HabitSelectionViewModel { fatalError() }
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

private struct MockProfileStatusProvider: ProfileStatusProviding {
    func profileStatus(for id: UUID) async throws -> ProfileStatus { .complete }
}

@MainActor
private struct MockVisionProvider: OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?) { }
}
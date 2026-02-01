import Foundation
import Supabase
import SwiftUI

@MainActor
protocol AppContainerProtocol: AnyObject {
    var config: AppConfigProtocol { get }
    var authStore: AuthStore { get }
    var authManager: AuthSessionManager { get }
    var authFlowManager: AuthFlowManager { get }
    var subscriptionManager: SubscriptionManager { get }
    var giftCardOfferManager: GiftCardOfferManager { get }
    var deepLinkManager: DeepLinkManager { get }
    
    // Infrastructure & Services
    var client: SupabaseClient { get }
    var authCoordinator: AuthCoordinator { get }
    var focusOrchestrator: FocusServiceProtocol { get }
    var habitWidgetActionProcessor: HabitWidgetActionProcessor { get }
    var habitWidgetSnapshotWriter: HabitWidgetSnapshotWriter { get }
    var scheduleBlockingService: ScheduleBlockingService { get }
    var timerRecoveryCoordinator: RecoverableTimerCoordinator { get }
    var habitSystemEngine: HabitSystemEngine { get }
    var loginStreakService: AuthLoginStreakService { get }
    var shieldRepository: ShieldRepositoryProtocol { get }
    var blockingCoordinator: BlockingCoordinator { get }
    var habitMutationService: HabitMutationService { get }
    var habitDraftService: HabitDraftService { get }
    var pushNotificationService: PushNotificationService { get }
    var systemServicesBundle: SystemServicesBundle { get }
    
    // System Services
    var urlOpener: URLOpening { get }
    var imageCache: ImageCaching { get }
    var notificationAuthorizationService: NotificationAuthorizationProviding { get }
    var keyboardDismisser: KeyboardDismissing { get }
    var subscriptionStatusProvider: SubscriptionStatusProviding { get }
    var habitInspirationAvailabilityProvider: AIModelAvailabilityProviding { get }
    var habitInspirationAIService: HabitInspirationGenerating { get }
    var habitInspirationStaticService: HabitInspirationGenerating { get }
    var remoteNotificationRegistrar: RemoteNotificationRegistering { get }
    
    // Feature Services
    var contactsService: ContactsServiceProtocol { get }
    var habitStatsService: HabitStatsServiceProtocol { get }
    var hapticService: HapticServiceProtocol { get }
    var visionService: VisionService { get }
    var friendsService: FriendsService { get }
    var leaderboardService: LeaderboardServiceProtocol { get }
    var habitFacade: HabitFacadeProtocol { get }
    var profileDashboardService: ProfileDashboardService { get }
    
    // User & Profile
    var profileService: ProfileService { get }
    var profileManager: ProfileManager { get }
    var avatarStore: AvatarStore { get }
    
    // ViewModel Factories
    func makeHabitsViewModel() -> HabitsViewModel
    func makeHabitInspirationViewModel() -> HabitInspirationViewModel
    func makeSettingsViewModel() -> SettingsViewModel
    func makeHabitDetailViewModel(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date) -> HabitDetailViewModel
    func makeHabitDetailViewModel(item: HabitInstance, date: Date) -> HabitDetailViewModel
    func makeHabitCreationViewModel(initial: HabitDraft?) -> HabitCreationViewModel
    func makeAuthViewModel() -> AuthViewModel
    func makeOnboardingAddFriendsViewModel() -> AuthAddFriendsViewModel
    func makePaywallViewModel() -> PaywallViewModel
    func makeVisionPickerViewModel(mode: VisionPickerViewModel.Mode, initialName: String, initialEmoji: String, userId: UUID?) -> VisionPickerViewModel
    func makeProfileViewModel() -> ProfileViewModel
    func makeFriendsViewModel() -> FriendsViewModel
    func makeLeaderboardViewModel() -> LeaderboardViewModel
    func makePublicProfileViewModel(userId: UUID, prefill: PublicProfilePrefill?) -> PublicProfileViewModel
    func makeStreakDetailViewModel(streakCount: Int) -> StreakDetailViewModel
}

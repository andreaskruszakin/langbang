import Foundation
import Supabase
import SwiftUI

@MainActor
protocol AppContainerProtocol: PresentationDependencyFactory {
    var config: AppConfigProtocol { get }
    var authManager: AuthSessionManager { get }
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
    func withAppContainer(_ dependencies: PresentationDependencyFactory) -> some View {
        self.environment(\.appDependencies, dependencies)
            .environment(dependencies.authStore)
            .environment(dependencies.authFlowManager)
            .environment(dependencies.subscriptionManager)
            .environment(dependencies.giftCardOfferManager)
            .environment(dependencies.deepLinkManager)
    }
}

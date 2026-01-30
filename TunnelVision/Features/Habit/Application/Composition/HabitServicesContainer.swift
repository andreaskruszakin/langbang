import Foundation

/// Facade that groups habit-related services.
/// Thin wrapper over AppDependencies to ensure single source of truth.
@MainActor
struct HabitServices {
    private let deps: AppDependencies

    init(deps: AppDependencies) {
        self.deps = deps
    }

    var feedRepository: HabitFeedRepository { deps.habitFacade.data.feed }
    var queryService: HabitQueryServiceType { deps.habitFacade.data.query as! HabitQueryServiceType }
    var occurrenceService: OccurrenceServiceType { deps.habitFacade.actions.occurrence }
    var habitDraftService: HabitDraftService { deps.habitFacade.account.draft }
    var habitMutationService: HabitMutationService { deps.habitFacade.actions.mutation }
    var visionService: VisionService { deps.visionService }
    var blockConfigService: HabitBlockConfigService { deps.blockConfigService }
    var authStore: AuthStore { deps.authStore }
    var detailDataService: HabitDetailDataServiceType { 
        RemoteHabitDetailDataService(habitRepository: deps.repositoryRegistry.habitRepository)
    }
    var detailProgressService: HabitDetailProgressServiceType { deps.habitFacade.detailProgressService }
    var autoStartService: HabitScheduleAutoStartServiceType { deps.habitScheduleAutoStartService }
    var blockingCoordinator: BlockingCoordinator { deps.habitFacade.actions.blocking }
    var shieldRepository: ShieldRepository { deps.shieldRepository }
    var persistedTimerRepository: PersistedTimerRepository { deps.persistedTimerRepository }
    var retroactiveCompletionService: RetroactiveCompletionService { deps.habitFacade.actions.retroactive }
    var loginStreakService: AuthLoginStreakService { deps.habitFacade.account.loginStreak }
    var offlineQueue: OfflineMutationQueue { deps.offlineMutationQueue }
    var habitOutbox: HabitOutboxQueue { deps.habitOutboxQueue }

    static func live(deps: AppDependencies) -> HabitServices {
        return HabitServices(deps: deps)
    }
}

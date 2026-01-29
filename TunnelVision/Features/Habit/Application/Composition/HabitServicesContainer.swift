import Foundation

/// Facade that groups habit-related services.
/// Thin wrapper over AppDependencies to ensure single source of truth.
@MainActor
struct HabitServices {
    private let deps: AppDependencies

    init(deps: AppDependencies) {
        self.deps = deps
    }

    var feedRepository: HabitFeedRepository { deps.habitFacade.feedRepository }
    var queryService: HabitQueryServiceType { deps.habitFacade.queryService as! HabitQueryServiceType }
    var occurrenceService: OccurrenceServiceType { deps.habitFacade.occurrenceService }
    var habitDraftService: HabitDraftService { deps.habitFacade.habitDraftService }
    var habitMutationService: HabitMutationService { deps.habitFacade.mutationService }
    var visionService: VisionService { deps.visionService }
    var blockConfigService: HabitBlockConfigService { deps.blockConfigService }
    var authStore: AuthStore { deps.authStore }
    var detailDataService: HabitDetailDataServiceType { 
        SupabaseHabitDetailDataService(habitRepository: deps.repositoryRegistry.habitRepository)
    }
    var detailProgressService: HabitDetailProgressServiceType { deps.habitFacade.detailProgressService }
    var autoStartService: HabitScheduleAutoStartServiceType { deps.habitScheduleAutoStartService }
    var blockingCoordinator: BlockingCoordinator { deps.blockingCoordinator }
    var shieldRepository: ShieldRepository { deps.shieldRepository }
    var persistedTimerRepository: PersistedTimerRepository { deps.persistedTimerRepository }
    var retroactiveCompletionService: RetroactiveCompletionService { deps.retroactiveCompletionService }
    var loginStreakService: AuthLoginStreakService { deps.loginStreakService }
    var offlineQueue: OfflineMutationQueue { deps.offlineMutationQueue }
    var habitOutbox: HabitOutboxQueue { deps.habitOutboxQueue }

    static func live(deps: AppDependencies) -> HabitServices {
        return HabitServices(deps: deps)
    }
}

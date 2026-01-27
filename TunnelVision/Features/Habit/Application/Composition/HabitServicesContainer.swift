import Foundation

struct HabitServices {
    let feedRepository: HabitFeedRepository
    let queryService: HabitQueryServiceType
    let occurrenceService: OccurrenceServiceType
    let habitDraftService: HabitDraftService
    let habitMutationService: HabitMutationService
    let visionService: VisionService
    let blockConfigService: HabitBlockConfigService
    let authStore: AuthStore
    let detailDataService: HabitDetailDataServiceType
    let detailProgressService: HabitDetailProgressServiceType
    let autoStartService: HabitScheduleAutoStartServiceType
    let blockingService: HabitBlockingService
    let shieldRepository: ShieldRepository
    let persistedTimerRepository: PersistedTimerRepository
    let retroactiveCompletionService: RetroactiveCompletionService
    let loginStreakService: AuthLoginStreakService
    let offlineQueue: OfflineMutationQueue

    @MainActor
    static func live(deps: AppDependencies) -> HabitServices {
        let registry = deps.repositoryRegistry
        return buildServices(
            habitRepository: registry.habitRepository,
            habitSummaryRepository: registry.habitSummaryRepository,
            edgeRepository: registry.edgeRepository,
            visionRepository: registry.visionRepository,
            authStore: deps.authStore,
            habitDraftCache: deps.habitDraftCache,
            visionService: deps.visionService,
            blockConfigService: deps.blockConfigService,
            autoStartService: deps.habitScheduleAutoStartService,
            blockingService: deps.habitBlockingService,
            shieldRepository: deps.shieldRepository,
            persistedTimerRepository: deps.persistedTimerRepository,
            retroactiveCompletionService: deps.retroactiveCompletionService,
            loginStreakService: deps.loginStreakService,
            offlineQueue: deps.offlineMutationQueue
        )
    }

    @MainActor
    private static func buildServices(
        habitRepository: HabitRepositoryProtocol,
        habitSummaryRepository: HabitSummaryRepositoryProtocol,
        edgeRepository: EdgeRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol,
        authStore: AuthStore,
        habitDraftCache: HabitDraftCache,
        visionService: VisionService,
        blockConfigService: HabitBlockConfigService,
        autoStartService: HabitScheduleAutoStartServiceType,
        blockingService: HabitBlockingService,
        shieldRepository: ShieldRepository,
        persistedTimerRepository: PersistedTimerRepository,
        retroactiveCompletionService: RetroactiveCompletionService,
        loginStreakService: AuthLoginStreakService,
        offlineQueue: OfflineMutationQueue
    ) -> HabitServices {
        let feedQueryService = HabitFeedQueryService(
            habitRepository: habitRepository,
            habitSummaryRepository: habitSummaryRepository,
            sessionProvider: authStore,
            autoStartService: autoStartService,
            mapper: HabitFeedMapper(),
            shieldRepository: shieldRepository
        )

        let occurrenceBase = HabitOccurrenceMutationService(
            habitRepository: habitRepository,
            edgeRepository: edgeRepository,
            habitSummaryRepository: habitSummaryRepository,
            sessionProvider: authStore
        )

        let feedRepository = HabitFeedRepositoryImpl(
            queryService: feedQueryService,
            mutationService: occurrenceBase
        )

        let queryService = SupabaseHabitQueryService(
            feed: feedRepository,
            habitRepository: habitRepository,
            sessionProvider: authStore
        )
        let cachedQueryService = CachedHabitQueryService(
            base: queryService,
            sessionProvider: authStore
        )

        let occurrenceService = QueuedOccurrenceService(base: occurrenceBase, queue: offlineQueue)

        let habitDraftService = HabitDraftService(
            habitRepository: habitRepository,
            visionRepository: visionRepository,
            cache: habitDraftCache
        )

        let habitMutationService = HabitMutationService(
            habitRepository: habitRepository,
            sessionProvider: authStore,
            defaultVisionProvider: visionService,
            draftCache: habitDraftCache,
            shieldRepository: shieldRepository
        )

        let detailDataService = SupabaseHabitDetailDataService(habitRepository: habitRepository)
        let detailProgressService = SupabaseHabitDetailProgressService(feed: feedRepository)

        return HabitServices(
            feedRepository: feedRepository,
            queryService: cachedQueryService,
            occurrenceService: occurrenceService,
            habitDraftService: habitDraftService,
            habitMutationService: habitMutationService,
            visionService: visionService,
            blockConfigService: blockConfigService,
            authStore: authStore,
            detailDataService: detailDataService,
            detailProgressService: detailProgressService,
            autoStartService: autoStartService,
            blockingService: blockingService,
            shieldRepository: shieldRepository,
            persistedTimerRepository: persistedTimerRepository,
            retroactiveCompletionService: retroactiveCompletionService,
            loginStreakService: loginStreakService,
            offlineQueue: offlineQueue
        )
    }
}

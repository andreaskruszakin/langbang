import Foundation

struct HabitServices {
    let feedService: HabitsFeedService
    let queryService: HabitQueryServiceType
    let occurrenceService: OccurrenceServiceType
    let habitDraftService: HabitDraftService
    let habitMutationService: HabitMutationService
    let visionService: VisionService
    let habitsCrudService: HabitsCrudService
    let blockConfigService: HabitBlockConfigService
    let authStore: AuthStore
    let detailDataService: HabitDetailDataServiceType
    let detailProgressService: HabitDetailProgressServiceType
    let autoStartService: HabitScheduleAutoStartServiceType
    let blockingService: HabitBlockingService
    let retroactiveCompletionService: RetroactiveCompletionService
    let loginStreakService: LoginStreakService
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
            habitsCrudService: deps.habitsCrudService,
            blockConfigService: deps.blockConfigService,
            analyticsService: deps.analyticsService,
            autoStartService: deps.habitScheduleAutoStartService,
            blockingService: deps.habitBlockingService,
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
        habitsCrudService: HabitsCrudService,
        blockConfigService: HabitBlockConfigService,
        analyticsService: AnalyticsService,
        autoStartService: HabitScheduleAutoStartServiceType,
        blockingService: HabitBlockingService,
        retroactiveCompletionService: RetroactiveCompletionService,
        loginStreakService: LoginStreakService,
        offlineQueue: OfflineMutationQueue
    ) -> HabitServices {
        let feedQueryService = HabitFeedQueryService(
            habitRepository: habitRepository,
            habitSummaryRepository: habitSummaryRepository,
            sessionProvider: authStore,
            autoStartService: autoStartService,
            mappingService: HabitFeedMappingService(habitRepository: habitRepository)
        )

        let occurrenceBase = HabitOccurrenceMutationService(
            habitRepository: habitRepository,
            edgeRepository: edgeRepository,
            habitSummaryRepository: habitSummaryRepository,
            sessionProvider: authStore
        )

        let feedService = SupabaseHabitsFeedService(
            queryService: feedQueryService,
            mutationService: occurrenceBase
        )

        let queryService = SupabaseHabitQueryService(
            feed: feedService,
            habitRepository: habitRepository,
            sessionProvider: authStore,
            analytics: analyticsService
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
            draftCache: habitDraftCache
        )

        let detailDataService = SupabaseHabitDetailDataService(habitRepository: habitRepository)
        let detailProgressService = SupabaseHabitDetailProgressService(feed: feedService)

        return HabitServices(
            feedService: feedService,
            queryService: cachedQueryService,
            occurrenceService: occurrenceService,
            habitDraftService: habitDraftService,
            habitMutationService: habitMutationService,
            visionService: visionService,
            habitsCrudService: habitsCrudService,
            blockConfigService: blockConfigService,
            authStore: authStore,
            detailDataService: detailDataService,
            detailProgressService: detailProgressService,
            autoStartService: autoStartService,
            blockingService: blockingService,
            retroactiveCompletionService: retroactiveCompletionService,
            loginStreakService: loginStreakService,
            offlineQueue: offlineQueue
        )
    }
}

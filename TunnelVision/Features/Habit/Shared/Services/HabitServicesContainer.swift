import Foundation

struct HabitServices {
    let feedService: HabitsFeedService
    let queryService: HabitQueryServiceType
    let occurrenceService: OccurrenceServiceType
    let habitService: HabitService
    let visionService: VisionService
    let habitsCrudService: HabitsCrudService
    let blockConfigService: HabitBlockConfigService
    let authStore: AuthStore
    let cacheService: HabitCacheServiceType
    let realtimeService: HabitRealtimeServiceType
    let detailDataService: HabitDetailDataServiceType
    let detailProgressService: HabitDetailProgressServiceType

    @MainActor
    static func live(manager: SupabaseManager) -> HabitServices {
        let habitRepository = manager.repositoryRegistry.habitRepository
        let habitSummaryRepository = manager.repositoryRegistry.habitSummaryRepository
        let edgeRepository = manager.repositoryRegistry.edgeRepository

        let feedQueryService = HabitFeedQueryService(
            habitRepository: habitRepository,
            habitSummaryRepository: habitSummaryRepository,
            sessionProvider: manager.authStore,
            autoStartService: HabitScheduleAutoStartService(habitRepository: habitRepository),
            mappingService: HabitFeedMappingService(habitRepository: habitRepository)
        )

        let occurrenceBase = HabitOccurrenceMutationService(
            habitRepository: habitRepository,
            edgeRepository: edgeRepository,
            habitSummaryRepository: habitSummaryRepository
        )

        let feedService = SupabaseHabitsFeedService(
            queryService: feedQueryService,
            mutationService: occurrenceBase
        )

        let queryService = SupabaseHabitQueryService(
            feed: feedService,
            habitRepository: habitRepository,
            sessionProvider: manager.authStore,
            analytics: AnalyticsService.shared
        )
        let cachedQueryService = CachedHabitQueryService(
            base: queryService,
            sessionProvider: manager.authStore
        )

        let occurrenceService = QueuedOccurrenceService(base: occurrenceBase, queue: .shared)

        let habitService = HabitService(
            habitRepository: habitRepository,
            visionRepository: manager.repositoryRegistry.visionRepository,
            sessionProvider: manager.authStore,
            visionService: manager.visionService
        )

        let visionService = manager.visionService
        let habitsCrudService = manager.habitsCrudService
        let blockConfigService = manager.blockConfigService
        let authStore = manager.authStore

        let cacheService = HabitCacheService(
            sessionProvider: manager.authStore,
            getFallbackUserId: { AuthSessionManager.lastAuthenticatedUserId() }
        )

        let realtimeService = HabitRealtimeService(manager: manager)

        let detailDataService = SupabaseHabitDetailDataService(habitRepository: habitRepository)
        let detailProgressService = SupabaseHabitDetailProgressService(feed: feedService)

        return HabitServices(
            feedService: feedService,
            queryService: cachedQueryService,
            occurrenceService: occurrenceService,
            habitService: habitService,
            visionService: visionService,
            habitsCrudService: habitsCrudService,
            blockConfigService: blockConfigService,
            authStore: authStore,
            cacheService: cacheService,
            realtimeService: realtimeService,
            detailDataService: detailDataService,
            detailProgressService: detailProgressService
        )
    }
}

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
    let realtimeService: HabitRealtimeServiceType
    let detailDataService: HabitDetailDataServiceType
    let detailProgressService: HabitDetailProgressServiceType

    @MainActor
    static func live(deps: AppDependencies) -> HabitServices {
        let habitRepository = deps.repositoryRegistry.habitRepository
        let habitSummaryRepository = deps.repositoryRegistry.habitSummaryRepository
        let edgeRepository = deps.repositoryRegistry.edgeRepository

        let feedQueryService = HabitFeedQueryService(
            habitRepository: habitRepository,
            habitSummaryRepository: habitSummaryRepository,
            sessionProvider: deps.authStore,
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
            sessionProvider: deps.authStore,
            analytics: AnalyticsService.shared
        )
        let cachedQueryService = CachedHabitQueryService(
            base: queryService,
            sessionProvider: deps.authStore
        )

        let occurrenceService = QueuedOccurrenceService(base: occurrenceBase, queue: .shared)

        let habitService = HabitService(
            habitRepository: habitRepository,
            visionRepository: deps.repositoryRegistry.visionRepository,
            sessionProvider: deps.authStore,
            visionService: deps.visionService
        )

        let visionService = deps.visionService
        let habitsCrudService = deps.habitsCrudService
        let blockConfigService = deps.blockConfigService
        let authStore = deps.authStore

        let realtimeService = HabitRealtimeService(manager: deps.supabaseManager)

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
            realtimeService: realtimeService,
            detailDataService: detailDataService,
            detailProgressService: detailProgressService
        )
    }

    @MainActor
    static func live(manager: SupabaseManager) -> HabitServices {
        live(deps: AppDependencies(managerProvider: { manager }))
    }
}

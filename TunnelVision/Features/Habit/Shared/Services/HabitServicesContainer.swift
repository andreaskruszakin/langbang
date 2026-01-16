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
        let registry = deps.repositoryRegistry
        return buildServices(
            habitRepository: registry.habitRepository,
            habitSummaryRepository: registry.habitSummaryRepository,
            edgeRepository: registry.edgeRepository,
            visionRepository: registry.visionRepository,
            authStore: deps.authStore,
            visionService: deps.visionService,
            habitsCrudService: deps.habitsCrudService,
            blockConfigService: deps.blockConfigService,
            realtimeRegistry: deps.realtimeRegistry
        )
    }

    /// Legacy factory method for compatibility during migration.
    /// ⚠️ DEPRECATED: Use `live(deps:)` with `AppDependencies` instead.
    @MainActor
    @available(*, deprecated, message: "Use live(deps:) instead")
    static func live(manager: SupabaseManager) -> HabitServices {
        let registry = manager.repositoryRegistry
        return buildServices(
            habitRepository: registry.habitRepository,
            habitSummaryRepository: registry.habitSummaryRepository,
            edgeRepository: registry.edgeRepository,
            visionRepository: registry.visionRepository,
            authStore: manager.authStore,
            visionService: manager.visionService,
            habitsCrudService: manager.habitsCrudService,
            blockConfigService: manager.blockConfigService,
            realtimeRegistry: manager.realtimeRegistry
        )
    }

    @MainActor
    private static func buildServices(
        habitRepository: HabitRepositoryProtocol,
        habitSummaryRepository: HabitSummaryRepositoryProtocol,
        edgeRepository: EdgeRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol,
        authStore: AuthStore,
        visionService: VisionService,
        habitsCrudService: HabitsCrudService,
        blockConfigService: HabitBlockConfigService,
        realtimeRegistry: RealtimeRegistry
    ) -> HabitServices {
        let feedQueryService = HabitFeedQueryService(
            habitRepository: habitRepository,
            habitSummaryRepository: habitSummaryRepository,
            sessionProvider: authStore,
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
            sessionProvider: authStore,
            analytics: AnalyticsService.shared
        )
        let cachedQueryService = CachedHabitQueryService(
            base: queryService,
            sessionProvider: authStore
        )

        let occurrenceService = QueuedOccurrenceService(base: occurrenceBase, queue: .shared)

        let habitService = HabitService(
            habitRepository: habitRepository,
            visionRepository: visionRepository,
            sessionProvider: authStore,
            visionService: visionService
        )

        let realtimeService = HabitRealtimeService(realtimeRegistry: realtimeRegistry)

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
}

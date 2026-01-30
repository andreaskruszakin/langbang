import Foundation

public final class HabitFacade: HabitFacadeProtocol {
    // MARK: - Sub-Facades
    
    private struct DataFacade: HabitDataFacade {
        let repository: HabitRepositoryProtocol
        let feed: HabitFeedRepository
        let query: HabitQueryService
        let orderStore: HabitOrderStoring
    }
    
    private struct ActionFacade: HabitActionFacade {
        let occurrence: OccurrenceServiceType
        let mutation: HabitMutationService
        let blocking: BlockingCoordinator
        let retroactive: RetroactiveCompletionService
    }
    
    private struct AccountFacade: HabitAccountFacade {
        let loginStreak: AuthLoginStreakService
        let draft: HabitDraftService
        let auth: AuthStore
    }
    
    public let data: HabitDataFacade
    public let actions: HabitActionFacade
    public let account: HabitAccountFacade
    
    // MARK: - Legacy
    
    public let habitRepository: HabitRepositoryProtocol
    public let feedRepository: HabitFeedRepository
    public let queryService: HabitQueryService
    public let occurrenceService: OccurrenceServiceType
    public let mutationService: HabitMutationService
    public let blockingCoordinator: BlockingCoordinator
    public let retroactiveCompletionService: RetroactiveCompletionService
    public let loginStreakService: AuthLoginStreakService
    public let habitOrderStore: HabitOrderStoring
    public let habitDraftService: HabitDraftService
    public let detailProgressService: HabitDetailProgressServiceType
    public let authStore: AuthStore
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        feedRepository: HabitFeedRepository,
        queryService: HabitQueryService,
        occurrenceService: OccurrenceServiceType,
        mutationService: HabitMutationService,
        blockingCoordinator: BlockingCoordinator,
        retroactiveCompletionService: RetroactiveCompletionService,
        loginStreakService: AuthLoginStreakService,
        habitOrderStore: HabitOrderStoring,
        habitDraftService: HabitDraftService,
        detailProgressService: HabitDetailProgressServiceType,
        authStore: AuthStore
    ) {
        self.habitRepository = habitRepository
        self.feedRepository = feedRepository
        self.queryService = queryService
        self.occurrenceService = occurrenceService
        self.mutationService = mutationService
        self.blockingCoordinator = blockingCoordinator
        self.retroactiveCompletionService = retroactiveCompletionService
        self.loginStreakService = loginStreakService
        self.habitOrderStore = habitOrderStore
        self.habitDraftService = habitDraftService
        self.detailProgressService = detailProgressService
        self.authStore = authStore
        
        // Initialize sub-facades
        self.data = DataFacade(repository: habitRepository, feed: feedRepository, query: queryService, orderStore: habitOrderStore)
        self.actions = ActionFacade(occurrence: occurrenceService, mutation: mutationService, blocking: blockingCoordinator, retroactive: retroactiveCompletionService)
        self.account = AccountFacade(loginStreak: loginStreakService, draft: habitDraftService, auth: authStore)
    }
}
import Foundation

public final class HabitFacade: HabitFacadeProtocol {
    // MARK: - Sub-Facades
    
    private struct DataFacade: HabitDataFacade {
        let repository: HabitRepositoryProtocol
        let feed: HabitFeedRepository
        let query: HabitQueryServiceType
        let orderStore: HabitOrderStoring
        let disableState: HabitDisableStateProtocol
    }
    
    private struct ActionFacade: HabitActionFacade {
        let occurrence: OccurrenceServiceType
        let mutation: HabitMutationServiceType
        let blocking: BlockingCoordinator
    }
    
    private struct AccountFacade: HabitAccountFacade {
        let loginStreak: AuthLoginStreakServiceProtocol
        let draft: HabitDraftServiceType
        let auth: AuthStoreProtocol
    }
    
    public let data: HabitDataFacade
    public let actions: HabitActionFacade
    public let account: HabitAccountFacade

    // MARK: - Legacy
    
    public let habitRepository: HabitRepositoryProtocol
    public let feedRepository: HabitFeedRepository
    public let queryService: HabitQueryServiceType
    public let occurrenceService: OccurrenceServiceType
    public let mutationService: HabitMutationServiceType
    public let blockingCoordinator: BlockingCoordinator
    public let loginStreakService: AuthLoginStreakServiceProtocol
    public let habitOrderStore: HabitOrderStoring
    public let habitDraftService: HabitDraftServiceType
    public let detailProgressService: HabitDetailProgressServiceType
    public let disableState: HabitDisableStateProtocol
    public let authStore: AuthStoreProtocol
    public let visionService: VisionServiceProtocol
    public let blockConfigService: HabitBlockConfigServiceProtocol
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        feedRepository: HabitFeedRepository,
        queryService: HabitQueryServiceType,
        occurrenceService: OccurrenceServiceType,
        mutationService: HabitMutationServiceType,
        blockingCoordinator: BlockingCoordinator,
        loginStreakService: AuthLoginStreakServiceProtocol,
        habitOrderStore: HabitOrderStoring,
        habitDraftService: HabitDraftServiceType,
        detailProgressService: HabitDetailProgressServiceType,
        disableState: HabitDisableStateProtocol,
        authStore: AuthStoreProtocol,
        visionService: VisionServiceProtocol,
        blockConfigService: HabitBlockConfigServiceProtocol
    ) {
        self.habitRepository = habitRepository
        self.feedRepository = feedRepository
        self.queryService = queryService
        self.occurrenceService = occurrenceService
        self.mutationService = mutationService
        self.blockingCoordinator = blockingCoordinator
        self.loginStreakService = loginStreakService
        self.habitOrderStore = habitOrderStore
        self.habitDraftService = habitDraftService
        self.detailProgressService = detailProgressService
        self.disableState = disableState
        self.authStore = authStore
        self.visionService = visionService
        self.blockConfigService = blockConfigService
    
        // Initialize sub-facades
        self.data = DataFacade(repository: habitRepository, feed: feedRepository, query: queryService, orderStore: habitOrderStore, disableState: disableState)
        self.actions = ActionFacade(occurrence: occurrenceService, mutation: mutationService, blocking: blockingCoordinator)
        self.account = AccountFacade(loginStreak: loginStreakService, draft: habitDraftService, auth: authStore)
    }   
}
    
    
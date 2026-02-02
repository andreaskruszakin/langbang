import Foundation

public final class HabitFacade: HabitFacadeProtocol {
    // MARK: - Sub-Facades
    
    private struct DataFacade: HabitDataFacade {
        let repository: HabitRepositoryProtocol
        let feed: HabitFeedRepositoryProtocol
        let query: HabitQueryServiceProtocol
        let orderStore: HabitOrderStoringProtocol
        let disableState: HabitDisableStateProtocol
    }
    
    private struct ActionFacade: HabitActionFacade {
        let occurrence: OccurrenceServiceProtocol
        let mutation: HabitMutationServiceProtocol
        let blocking: BlockingCoordinatorProtocol
    }
    
    private struct AccountFacade: HabitAccountFacade {
        let loginStreak: AuthLoginStreakServiceProtocol
        let draft: HabitDraftServiceProtocol
        let auth: AuthStoreProtocol
    }
    
    public let data: HabitDataFacade
    public let actions: HabitActionFacade
    public let account: HabitAccountFacade

    public let detailProgressService: HabitDetailProgressServiceProtocol
    public let visionService: VisionServiceProtocol
    public let blockConfigService: HabitBlockConfigServiceProtocol
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        feedRepository: HabitFeedRepositoryProtocol,
        queryService: HabitQueryServiceProtocol,
        occurrenceService: OccurrenceServiceProtocol,
        mutationService: HabitMutationServiceProtocol,
        blockingCoordinator: BlockingCoordinatorProtocol,
        loginStreakService: AuthLoginStreakServiceProtocol,
        habitOrderStore: HabitOrderStoringProtocol,
        habitDraftService: HabitDraftServiceProtocol,
        detailProgressService: HabitDetailProgressServiceProtocol,
        disableState: HabitDisableStateProtocol,
        authStore: AuthStoreProtocol,
        visionService: VisionServiceProtocol,
        blockConfigService: HabitBlockConfigServiceProtocol
    ) {
        self.detailProgressService = detailProgressService
        self.visionService = visionService
        self.blockConfigService = blockConfigService
    
        // Initialize sub-facades
        self.data = DataFacade(repository: habitRepository, feed: feedRepository, query: queryService, orderStore: habitOrderStore, disableState: disableState)
        self.actions = ActionFacade(occurrence: occurrenceService, mutation: mutationService, blocking: blockingCoordinator)
        self.account = AccountFacade(loginStreak: loginStreakService, draft: habitDraftService, auth: authStore)
    }   
}
    
    
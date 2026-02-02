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

    public let detailProgressService: HabitDetailProgressServiceType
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
        self.detailProgressService = detailProgressService
        self.visionService = visionService
        self.blockConfigService = blockConfigService
    
        // Initialize sub-facades
        self.data = DataFacade(repository: habitRepository, feed: feedRepository, query: queryService, orderStore: habitOrderStore, disableState: disableState)
        self.actions = ActionFacade(occurrence: occurrenceService, mutation: mutationService, blocking: blockingCoordinator)
        self.account = AccountFacade(loginStreak: loginStreakService, draft: habitDraftService, auth: authStore)
    }   
}
    
    
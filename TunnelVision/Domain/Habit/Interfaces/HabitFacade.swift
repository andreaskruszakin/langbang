import Foundation

// MARK: - Sub-Facades

public protocol HabitDataFacade: Sendable {
    var repository: HabitRepositoryProtocol { get }
    var feed: HabitFeedRepository { get }
    var query: HabitQueryServiceType { get }
    var orderStore: HabitOrderStoring { get }
}

public protocol HabitActionFacade: Sendable {
    var occurrence: OccurrenceServiceType { get }
    var mutation: HabitMutationServiceType { get }
    var blocking: BlockingCoordinator { get }
}

public protocol HabitAccountFacade: Sendable {
    var loginStreak: AuthLoginStreakService { get }
    var draft: HabitDraftServiceType { get }
    var auth: AuthStore { get }
}

// MARK: - Main Facade

public protocol HabitFacadeProtocol: AnyObject {
    var data: HabitDataFacade { get }
    var actions: HabitActionFacade { get }
    var account: HabitAccountFacade { get }
    
    // Legacy support (to be removed gradually)
    var habitRepository: HabitRepositoryProtocol { get }
    var feedRepository: HabitFeedRepository { get }
    var queryService: HabitQueryServiceType { get }
    var occurrenceService: OccurrenceServiceType { get }
    var mutationService: HabitMutationServiceType { get }
    var blockingCoordinator: BlockingCoordinator { get }
    var loginStreakService: AuthLoginStreakService { get }
    var habitOrderStore: HabitOrderStoring { get }
    var habitDraftService: HabitDraftServiceType { get }
    var detailProgressService: HabitDetailProgressServiceType { get }
    var authStore: AuthStore { get }
    
    // Added services
    var visionService: VisionService { get }
    var blockConfigService: HabitBlockConfigServiceProtocol { get }
}

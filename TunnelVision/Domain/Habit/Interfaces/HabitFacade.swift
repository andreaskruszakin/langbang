import Foundation

// MARK: - Sub-Facades

public protocol HabitDataFacade: Sendable {
    var repository: HabitRepositoryProtocol { get }
    var feed: HabitFeedRepository { get }
    var query: HabitQueryServiceType { get }
    var orderStore: HabitOrderStoring { get }
    var disableState: HabitDisableStateProtocol { get }
}

public protocol HabitActionFacade: Sendable {
    var occurrence: OccurrenceServiceType { get }
    var mutation: HabitMutationServiceType { get }
    var blocking: BlockingCoordinator { get }
}

public protocol HabitAccountFacade: Sendable {
    var loginStreak: AuthLoginStreakServiceProtocol { get }
    var draft: HabitDraftServiceType { get }
    var auth: AuthStoreProtocol { get }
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
    var loginStreakService: AuthLoginStreakServiceProtocol { get }
    var habitOrderStore: HabitOrderStoring { get }
    var habitDraftService: HabitDraftServiceType { get }
    var detailProgressService: HabitDetailProgressServiceType { get }
    var authStore: AuthStoreProtocol { get }
    
    // Added services
    var visionService: VisionServiceProtocol { get }
    var blockConfigService: HabitBlockConfigServiceProtocol { get }
}

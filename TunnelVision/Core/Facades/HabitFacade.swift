import Foundation

// MARK: - Sub-Facades

public protocol HabitDataFacade: Sendable {
    var repository: HabitRepositoryProtocol { get }
    var feed: HabitFeedRepository { get }
    var query: HabitQueryService { get }
    var orderStore: HabitOrderStoring { get }
}

public protocol HabitActionFacade: Sendable {
    var occurrence: OccurrenceServiceType { get }
    var mutation: HabitMutationService { get }
    var blocking: BlockingCoordinator { get }
    var retroactive: RetroactiveCompletionService { get }
}

public protocol HabitAccountFacade: Sendable {
    var loginStreak: AuthLoginStreakService { get }
    var draft: HabitDraftService { get }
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
    var queryService: HabitQueryService { get }
    var occurrenceService: OccurrenceServiceType { get }
    var mutationService: HabitMutationService { get }
    var blockingCoordinator: BlockingCoordinator { get }
    var retroactiveCompletionService: RetroactiveCompletionService { get }
    var loginStreakService: AuthLoginStreakService { get }
    var habitOrderStore: HabitOrderStoring { get }
    var habitDraftService: HabitDraftService { get }
    var detailProgressService: HabitDetailProgressServiceType { get }
    var authStore: AuthStore { get }
}

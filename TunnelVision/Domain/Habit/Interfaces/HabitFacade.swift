import Foundation

// MARK: - Sub-Facades

public protocol HabitDataFacade: Sendable {
    var repository: HabitRepositoryProtocol { get }
    var feed: HabitFeedRepositoryProtocol { get }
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
    
    // Core services that aren't grouped yet
    var detailProgressService: HabitDetailProgressServiceType { get }
    var visionService: VisionServiceProtocol { get }
    var blockConfigService: HabitBlockConfigServiceProtocol { get }
}

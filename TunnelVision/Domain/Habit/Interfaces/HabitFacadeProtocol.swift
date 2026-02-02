import Foundation

// MARK: - Sub-Facades

public protocol HabitDataFacade: Sendable {
    var repository: HabitRepositoryProtocol { get }
    var feed: HabitFeedRepositoryProtocol { get }
    var query: HabitQueryServiceProtocol { get }
    var orderStore: HabitOrderStoringProtocol { get }
    var disableState: HabitDisableStateProtocol { get }
}

public protocol HabitActionFacade: Sendable {
    var occurrence: OccurrenceServiceProtocol { get }
    var mutation: HabitMutationServiceProtocol { get }
    var blocking: BlockingCoordinatorProtocol { get }
}

public protocol HabitAccountFacade: Sendable {
    var loginStreak: AuthLoginStreakServiceProtocol { get }
    var draft: HabitDraftServiceProtocol { get }
    var auth: AuthStoreProtocol { get }
}

// MARK: - Main Facade

public protocol HabitFacadeProtocol: AnyObject {
    var data: HabitDataFacade { get }
    var actions: HabitActionFacade { get }
    var account: HabitAccountFacade { get }
    
    // Core services that aren't grouped yet
    var detailProgressService: HabitDetailProgressServiceProtocol { get }
    var visionService: VisionServiceProtocol { get }
    var blockConfigService: HabitBlockConfigServiceProtocol { get }
}

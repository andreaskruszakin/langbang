import Foundation

public protocol HabitFacade: AnyObject {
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

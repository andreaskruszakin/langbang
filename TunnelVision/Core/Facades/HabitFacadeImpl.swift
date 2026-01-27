import Foundation

final class HabitFacadeImpl: HabitFacade {
    let habitRepository: HabitRepositoryProtocol
    let feedRepository: HabitFeedRepository
    let queryService: HabitQueryService
    let occurrenceService: OccurrenceServiceType
    let mutationService: HabitMutationService
    let blockingService: HabitBlockingService
    let retroactiveCompletionService: RetroactiveCompletionService
    let loginStreakService: AuthLoginStreakService
    let habitOrderStore: HabitOrderStoring
    let habitDraftService: HabitDraftService
    let detailProgressService: HabitDetailProgressServiceType
    let authStore: AuthStore
    
    init(
        habitRepository: HabitRepositoryProtocol,
        feedRepository: HabitFeedRepository,
        queryService: HabitQueryService,
        occurrenceService: OccurrenceServiceType,
        mutationService: HabitMutationService,
        blockingService: HabitBlockingService,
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
        self.blockingService = blockingService
        self.retroactiveCompletionService = retroactiveCompletionService
        self.loginStreakService = loginStreakService
        self.habitOrderStore = habitOrderStore
        self.habitDraftService = habitDraftService
        self.detailProgressService = detailProgressService
        self.authStore = authStore
    }
}

import Foundation

@MainActor
final class HabitFactory: HabitViewModelFactory {
    private let habitFacade: HabitFacadeProtocol
    private let systemServices: SystemServicesBundleProtocol
    private let giftCardOfferManager: GiftCardOfferManaging
    private let subscriptionManager: SubscriptionManagerProtocol
    private let authStore: AuthStoreProtocol
    private let progressStore: any DayProgressStoreProtocol
    private let inspirationAvailabilityProvider: AIModelAvailabilityProviding
    private let inspirationAIService: HabitInspirationGenerating
    private let inspirationStaticService: HabitInspirationGenerating
    private let insightAvailabilityProvider: AIModelAvailabilityProviding
    private let insightService: HabitInsightGenerating
    private let insightsService: HabitInsightsServiceProtocol
    
    init(
        habitFacade: HabitFacadeProtocol,
        systemServices: SystemServicesBundleProtocol,
        giftCardOfferManager: GiftCardOfferManaging,
        subscriptionManager: SubscriptionManagerProtocol,
        authStore: AuthStoreProtocol,
        progressStore: any DayProgressStoreProtocol,
        inspirationAvailabilityProvider: AIModelAvailabilityProviding,
        inspirationAIService: HabitInspirationGenerating,
        inspirationStaticService: HabitInspirationGenerating,
        insightAvailabilityProvider: AIModelAvailabilityProviding,
        insightService: HabitInsightGenerating,
        insightsService: HabitInsightsServiceProtocol
    ) {
        self.habitFacade = habitFacade
        self.systemServices = systemServices
        self.giftCardOfferManager = giftCardOfferManager
        self.subscriptionManager = subscriptionManager
        self.authStore = authStore
        self.progressStore = progressStore
        self.inspirationAvailabilityProvider = inspirationAvailabilityProvider
        self.inspirationAIService = inspirationAIService
        self.inspirationStaticService = inspirationStaticService
        self.insightAvailabilityProvider = insightAvailabilityProvider
        self.insightService = insightService
        self.insightsService = insightsService
    }
    
    func makeHabitsViewModel() -> HabitsViewModel {
        HabitsViewModel(
            habitFacade: habitFacade,
            systemServices: systemServices,
            giftCardManager: giftCardOfferManager,
            subscriptionManager: subscriptionManager,
            sessionProvider: authStore,
            progressStore: progressStore
        )
    }
    
    func makeHabitInspirationViewModel() -> HabitInspirationViewModel {
        HabitInspirationViewModel(
            availabilityProvider: inspirationAvailabilityProvider,
            aiGenerator: inspirationAIService,
            staticGenerator: inspirationStaticService
        )
    }
    
    func makeHabitDetailViewModel(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date) -> HabitDetailViewModel {
        HabitDetailViewModel(
            habitId: habitId,
            kind: kind,
            date: date,
            habitFacade: habitFacade,
            systemServices: systemServices,
            giftCardManager: giftCardOfferManager,
            insightAvailabilityProvider: insightAvailabilityProvider,
            insightGenerator: insightService,
            insightsService: insightsService
        )
    }
    
    func makeHabitDetailViewModel(item: HabitInstance, date: Date) -> HabitDetailViewModel {
        let kind: HabitDetailViewModel.HabitKind = {
            switch item.type {
            case .schedule: return .schedule
            case .timer: return .timer
            case .track: return .track
            }
        }()
        let initialData = HabitDetailViewModel.InitialData(from: item)
        return HabitDetailViewModel(
            habitId: item.id,
            kind: kind,
            date: date,
            initialData: initialData,
            habitFacade: habitFacade,
            systemServices: systemServices,
            giftCardManager: giftCardOfferManager,
            insightAvailabilityProvider: insightAvailabilityProvider,
            insightGenerator: insightService,
            insightsService: insightsService
        )
    }
    
    func makeHabitCreationViewModel(initial: HabitDraft?) -> HabitCreationViewModel {
        HabitCreationViewModel(
            habitFacade: habitFacade,
            initial: initial ?? HabitDraft()
        )
    }

    func makeHabitCreationViewModel(habitId: UUID) async throws -> HabitCreationViewModel {
        let draft = try await habitFacade.account.draft.loadHabitForEdit(id: habitId)
        return makeHabitCreationViewModel(initial: draft)
    }

    func deleteHabit(id: UUID) async throws {
        try await habitFacade.actions.mutation.deleteHabit(id: id)
    }

    func fetchHabitKind(id: UUID) async throws -> HabitDetailViewModel.HabitKind {
        let habit = try await habitFacade.data.repository.fetchHabit(id: id)
        switch habit.habitType {
        case .timer: return .timer
        case .schedule: return .schedule
        case .track: return .track
        }
    }

    func loadHabitDraft(id: UUID) async throws -> HabitDraft {
        try await habitFacade.account.draft.loadHabitForEdit(id: id)
    }

    func makeHabitSelectionViewModel() -> HabitSelectionViewModel {
        HabitSelectionViewModel(availabilityProvider: inspirationAvailabilityProvider)
    }
}

import Foundation

@MainActor
final class HabitFactory: HabitViewModelFactory {
    var habitInspirationAvailabilityProvider: AIModelAvailabilityProviding {
        inspirationAvailabilityProvider
    }
    
    var habitMutationService: HabitMutationService {
        _habitMutationService
    }
    
    var habitDraftService: HabitDraftService {
        _habitDraftService
    }
    
    var habitFacade: HabitFacadeProtocol {
        _habitFacade
    }
    
    private let _habitFacade: HabitFacadeProtocol
    private let _habitMutationService: HabitMutationService
    private let _habitDraftService: HabitDraftService
    private let systemServices: SystemServicesBundle
    private let giftCardOfferManager: GiftCardOfferManager
    private let subscriptionManager: SubscriptionManager
    private let authStore: AuthStore
    private let inspirationAvailabilityProvider: AIModelAvailabilityProviding
    private let inspirationAIService: HabitInspirationGenerating
    private let inspirationStaticService: HabitInspirationGenerating
    
    init(
        habitFacade: HabitFacadeProtocol,
        habitMutationService: HabitMutationService,
        habitDraftService: HabitDraftService,
        systemServices: SystemServicesBundle,
        giftCardOfferManager: GiftCardOfferManager,
        subscriptionManager: SubscriptionManager,
        authStore: AuthStore,
        inspirationAvailabilityProvider: AIModelAvailabilityProviding,
        inspirationAIService: HabitInspirationGenerating,
        inspirationStaticService: HabitInspirationGenerating
    ) {
        self._habitFacade = habitFacade
        self._habitMutationService = habitMutationService
        self._habitDraftService = habitDraftService
        self.systemServices = systemServices
        self.giftCardOfferManager = giftCardOfferManager
        self.subscriptionManager = subscriptionManager
        self.authStore = authStore
        self.inspirationAvailabilityProvider = inspirationAvailabilityProvider
        self.inspirationAIService = inspirationAIService
        self.inspirationStaticService = inspirationStaticService
    }
    
    func makeHabitsViewModel() -> HabitsViewModel {
        HabitsViewModel(
            habitFacade: habitFacade,
            systemServices: systemServices,
            giftCardManager: giftCardOfferManager,
            subscriptionManager: subscriptionManager,
            sessionProvider: authStore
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
            giftCardManager: giftCardOfferManager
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
            giftCardManager: giftCardOfferManager
        )
    }
    
    func makeHabitCreationViewModel(initial: HabitDraft?) -> HabitCreationViewModel {
        HabitCreationViewModel(
            habitFacade: habitFacade,
            initial: initial ?? HabitDraft()
        )
    }
}

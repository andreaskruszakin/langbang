import Foundation

@MainActor
final class HabitFactory: HabitViewModelFactory {
    private let habitFacade: HabitFacadeProtocol
    private let systemServices: SystemServicesBundleProtocol
    private let giftCardOfferManager: GiftCardOfferManaging
    private let subscriptionManager: SubscriptionManagerProtocol
    private let analyticsService: AnalyticsServiceProtocol?
    private let authStore: AuthStoreProtocol
    private let keyboardDismisser: KeyboardDismissingProtocol
    private let progressStore: any DayProgressStoreProtocol
    private let soundService: SoundServiceProtocol
    private let reflectionRepository: HabitReflectionRepositoryProtocol
    private let reflectionAvailabilityProvider: AIModelAvailabilityProviding
    private let reflectionAIService: HabitReflectionGenerating
    private let reflectionStaticService: HabitReflectionGenerating
    private let inspirationAvailabilityProvider: AIModelAvailabilityProviding
    private let inspirationAIService: HabitInspirationGenerating
    private let inspirationStaticService: HabitInspirationGenerating
    private let insightAvailabilityProvider: AIModelAvailabilityProviding
    private let insightService: HabitInsightGenerating
    private let insightsService: HabitInsightsServiceProtocol
    private let momentumSeedStore: HabitMomentumSeedStoreProtocol
    let rewardCardPersistenceService: RewardCardPersistenceServiceProtocol
    private let healthLinkRepository: HabitHealthLinkRepositoryProtocol
    private let healthDataService: HabitHealthDataServiceProtocol
    private let habitEventsBus: HabitEventsBusType
    private let widgetSetupPresentationStore: WidgetSetupPresentationStoreType
    
    init(
        habitFacade: HabitFacadeProtocol,
        systemServices: SystemServicesBundleProtocol,
        giftCardOfferManager: GiftCardOfferManaging,
        subscriptionManager: SubscriptionManagerProtocol,
        analyticsService: AnalyticsServiceProtocol?,
        authStore: AuthStoreProtocol,
        keyboardDismisser: KeyboardDismissingProtocol,
        progressStore: any DayProgressStoreProtocol,
        soundService: SoundServiceProtocol,
        reflectionRepository: HabitReflectionRepositoryProtocol,
        reflectionAvailabilityProvider: AIModelAvailabilityProviding,
        reflectionAIService: HabitReflectionGenerating,
        reflectionStaticService: HabitReflectionGenerating,
        inspirationAvailabilityProvider: AIModelAvailabilityProviding,
        inspirationAIService: HabitInspirationGenerating,
        inspirationStaticService: HabitInspirationGenerating,
        insightAvailabilityProvider: AIModelAvailabilityProviding,
        insightService: HabitInsightGenerating,
        insightsService: HabitInsightsServiceProtocol,
        momentumSeedStore: HabitMomentumSeedStoreProtocol,
        rewardCardPersistenceService: RewardCardPersistenceServiceProtocol,
        healthLinkRepository: HabitHealthLinkRepositoryProtocol,
        healthDataService: HabitHealthDataServiceProtocol,
        habitEventsBus: HabitEventsBusType,
        widgetSetupPresentationStore: WidgetSetupPresentationStoreType
    ) {
        self.habitFacade = habitFacade
        self.systemServices = systemServices
        self.giftCardOfferManager = giftCardOfferManager
        self.subscriptionManager = subscriptionManager
        self.analyticsService = analyticsService
        self.authStore = authStore
        self.keyboardDismisser = keyboardDismisser
        self.progressStore = progressStore
        self.soundService = soundService
        self.reflectionRepository = reflectionRepository
        self.reflectionAvailabilityProvider = reflectionAvailabilityProvider
        self.reflectionAIService = reflectionAIService
        self.reflectionStaticService = reflectionStaticService
        self.inspirationAvailabilityProvider = inspirationAvailabilityProvider
        self.inspirationAIService = inspirationAIService
        self.inspirationStaticService = inspirationStaticService
        self.insightAvailabilityProvider = insightAvailabilityProvider
        self.insightService = insightService
        self.insightsService = insightsService
        self.momentumSeedStore = momentumSeedStore
        self.rewardCardPersistenceService = rewardCardPersistenceService
        self.healthLinkRepository = healthLinkRepository
        self.healthDataService = healthDataService
        self.habitEventsBus = habitEventsBus
        self.widgetSetupPresentationStore = widgetSetupPresentationStore
    }
    
    func makeHabitsViewModel() -> HabitsViewModel {
        HabitsViewModel(
            habitFacade: habitFacade,
            systemServices: systemServices,
            giftCardManager: giftCardOfferManager,
            subscriptionManager: subscriptionManager,
            authStore: authStore,
            progressStore: progressStore,
            soundService: soundService,
            analyticsService: analyticsService,
            reflectionAvailabilityProvider: reflectionAvailabilityProvider,
            rewardCardPersistenceService: rewardCardPersistenceService,
            healthLinkRepository: healthLinkRepository,
            healthDataService: healthDataService,
            eventsBus: habitEventsBus,
            widgetSetupPresentationStore: widgetSetupPresentationStore
        )
    }

    func makeHabitReflectionDesignViewModel() -> HabitReflectionDesignViewModel {
        makeReflectionComposerViewModel(for: nil)
    }

    func makeHabitReflectionDesignViewModel(habit: HabitInstance) -> HabitReflectionDesignViewModel {
        makeReflectionComposerViewModel(for: habit)
    }

    func makeHabitReflectionDetailViewModel(
        habit: HabitInstance,
        reflection: HabitReflectionSummary
    ) -> HabitReflectionDetailViewModel {
        HabitReflectionDetailViewModel(
            reflection: reflection,
            habitName: habit.name,
            habitEmoji: habit.emoji,
            repository: reflectionRepository,
            sessionProvider: authStore
        )
    }

    func makeHabitReflectionsListViewModel(habit: HabitInstance) -> HabitReflectionsListViewModel {
        HabitReflectionsListViewModel(
            habitId: habit.id,
            habitName: habit.name,
            habitEmoji: habit.emoji,
            repository: reflectionRepository,
            sessionProvider: authStore
        )
    }

    private func makeReflectionComposerViewModel(for habit: HabitInstance?) -> HabitReflectionDesignViewModel {
        let question = "How did the goal go?"
        return HabitReflectionDesignViewModel(
            layout: .compose,
            habitId: habit?.id,
            habitName: habit?.name ?? "",
            question: question,
            headline: question,
            availabilityProvider: reflectionAvailabilityProvider,
            aiGenerator: reflectionAIService,
            fallbackGenerator: reflectionStaticService,
            reflectionRepository: reflectionRepository,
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

    func makeNewHabitDiscoveryViewModel() -> NewHabitDiscoveryViewModel {
        NewHabitDiscoveryViewModel()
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
            insightsService: insightsService,
            momentumSeedStore: momentumSeedStore,
            healthLinkRepository: healthLinkRepository,
            healthDataService: healthDataService,
            subscriptionManager: subscriptionManager,
            authStore: authStore,
            habitEventsBus: habitEventsBus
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
            insightsService: insightsService,
            momentumSeedStore: momentumSeedStore,
            healthLinkRepository: healthLinkRepository,
            healthDataService: healthDataService,
            subscriptionManager: subscriptionManager,
            authStore: authStore,
            habitEventsBus: habitEventsBus
        )
    }
    
    func makeHabitCreationViewModel(initial: HabitDraft?) -> HabitCreationViewModel {
        HabitCreationViewModel(
            habitFacade: habitFacade,
            analyticsService: analyticsService,
            healthLinkRepository: healthLinkRepository,
            healthDataService: healthDataService,
            subscriptionManager: subscriptionManager,
            keyboardDismisser: keyboardDismisser,
            habitEventsBus: habitEventsBus,
            initial: initial ?? HabitDraft()
        )
    }

    func makeHabitCreationViewModel(habitId: UUID) async throws -> HabitCreationViewModel {
        let draft = try await habitFacade.account.draft.loadHabitForEdit(id: habitId)
        return makeHabitCreationViewModel(initial: draft)
    }

    func makeHabitAppPickerViewModel() -> HabitAppPickerViewModel {
        HabitAppPickerViewModel(
            authorizationService: systemServices.screenTimeAuthorizationService
        )
    }

    func deleteHabit(id: UUID) async throws {
        try await habitFacade.actions.mutation.deleteHabit(id: id)
        habitEventsBus.send(.deleted(id))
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

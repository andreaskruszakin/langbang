import Foundation

@MainActor
protocol HabitViewModelFactory {
    var habitInspirationAvailabilityProvider: AIModelAvailabilityProviding { get }
    var habitFacade: HabitFacadeProtocol { get }
    var habitMutationService: HabitMutationService { get }
    var habitDraftService: HabitDraftService { get }
    func makeHabitsViewModel() -> HabitsViewModel
    func makeHabitInspirationViewModel() -> HabitInspirationViewModel
    func makeHabitDetailViewModel(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date) -> HabitDetailViewModel
    func makeHabitDetailViewModel(item: HabitInstance, date: Date) -> HabitDetailViewModel
    func makeHabitCreationViewModel(initial: HabitDraft?) -> HabitCreationViewModel
}

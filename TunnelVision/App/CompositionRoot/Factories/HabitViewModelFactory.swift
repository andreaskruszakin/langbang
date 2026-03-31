import Foundation

@MainActor
protocol HabitViewModelFactory {
    var rewardCardPersistenceService: RewardCardPersistenceServiceProtocol { get }
    func makeHabitsViewModel() -> HabitsViewModel
    func makeHabitReflectionDesignViewModel() -> HabitReflectionDesignViewModel
    func makeHabitReflectionDesignViewModel(habit: HabitInstance) -> HabitReflectionDesignViewModel
    func makeHabitReflectionDetailViewModel(habit: HabitInstance, reflection: HabitReflectionSummary) -> HabitReflectionDetailViewModel
    func makeHabitReflectionsListViewModel(habit: HabitInstance) -> HabitReflectionsListViewModel
    func makeHabitInspirationViewModel() -> HabitInspirationViewModel
    func makeNewHabitDiscoveryViewModel() -> NewHabitDiscoveryViewModel
    func makeHabitDetailViewModel(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date) -> HabitDetailViewModel
    func makeHabitDetailViewModel(item: HabitInstance, date: Date) -> HabitDetailViewModel
    func makeHabitCreationViewModel(initial: HabitDraft?) -> HabitCreationViewModel
    func makeHabitCreationViewModel(habitId: UUID) async throws -> HabitCreationViewModel
    func makeHabitAppPickerViewModel() -> HabitAppPickerViewModel
    func deleteHabit(id: UUID) async throws
    func fetchHabitKind(id: UUID) async throws -> HabitDetailViewModel.HabitKind
    func loadHabitDraft(id: UUID) async throws -> HabitDraft
    func makeHabitSelectionViewModel() -> HabitSelectionViewModel
}

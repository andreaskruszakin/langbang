import Foundation

/// Route for displaying habit detail.
struct HabitDetailRoute: Identifiable {
    let id: UUID
    let item: HabitInstance
    let date: Date
    
    init(item: HabitInstance, date: Date) {
        self.id = item.id
        self.item = item
        self.date = date
    }
}

/// Route for editing a habit draft.
struct HabitEditRoute: Identifiable {
    let id: UUID
    let viewModel: HabitCreationViewModel
}

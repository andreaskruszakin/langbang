import Foundation

/// Route for displaying habit action sheet.
struct HabitActionsRoute: Identifiable {
    let id: UUID  // Unique ID per presentation (not habit ID)
    let item: HabitInstance
    let date: Date

    init(item: HabitInstance, date: Date) {
        // Use a new UUID each time to avoid SwiftUI sheet conflicts on rapid reopen
        self.id = UUID()
        self.item = item
        self.date = date
    }
}

/// Route for displaying habit detail.
struct HabitDetailRoute: Identifiable {
    let id: UUID  // Unique ID per presentation (not habit ID)
    let item: HabitInstance
    let date: Date

    init(item: HabitInstance, date: Date) {
        // Use a new UUID each time to avoid SwiftUI sheet conflicts on rapid reopen
        self.id = UUID()
        self.item = item
        self.date = date
    }
}

/// Route for editing a habit draft.
struct HabitEditRoute: Identifiable {
    let id: UUID
    let draft: HabitDraft
}

/// Route for displaying habit reflections list.
struct HabitReflectionsRoute: Identifiable {
    let id: UUID
    let item: HabitInstance
    let date: Date

    init(item: HabitInstance, date: Date) {
        self.id = UUID()
        self.item = item
        self.date = date
    }
}

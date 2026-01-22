import Foundation

/// Lightweight model for reordering (avoids coupling to full Habit/HabitInstance).
struct HabitOrderItem: Identifiable, Equatable {
    let id: UUID
    let emoji: String
    let title: String
}

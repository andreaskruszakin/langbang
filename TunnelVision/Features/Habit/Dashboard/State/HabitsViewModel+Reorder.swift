import Foundation

@MainActor
extension HabitsViewModel {
    // MARK: - Reorder Data

    func fetchAllHabitOrderItems() async -> [HabitOrderItem] {
        guard sessionProvider.getCurrentSession()?.userId != nil else { return habitOrderItems }

        do {
            let habits = try await queryService.loadAllHabits()
            let ordered = HabitOrderStore.shared.sortedByOrder(habits, idKeyPath: \Habit.id)
            return ordered.map { HabitOrderItem(id: $0.id, emoji: $0.emoji, title: $0.title) }
        } catch {
            #if DEBUG
            print("❌ [HabitsVM] fetchAllHabitOrderItems failed: \(error)")
            #endif
            return habitOrderItems
        }
    }
}

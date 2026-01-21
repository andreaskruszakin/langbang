import Foundation

@MainActor
extension HabitsViewModel {
    func fetchAllHabitOrderItems() async -> [HabitOrderItem] {
        guard let habitRepository,
              let userId = sessionProvider.getCurrentSession()?.userId
        else { return habitOrderItems }

        do {
            let habits = try await habitRepository.fetchHabits(userId: userId)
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

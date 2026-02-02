import Foundation

@MainActor
extension HabitsViewModel {
    // MARK: - Reorder Data

    func fetchAllHabitOrderItems() async -> [HabitOrderItem] {
        guard sessionProvider.getCurrentSession()?.userId != nil else { return habitOrderItems }

        do {
            let habits = try await queryService.loadAllHabits()
            let uniqueHabits = dedupe(habits, id: \.id)
            let ordered = data.orderStore.sortedByOrder(uniqueHabits, idKeyPath: \Habit.id)
            return dedupe(ordered.map { HabitOrderItem(id: $0.id, emoji: $0.emoji, title: $0.title) }, id: \.id)
        } catch {
            #if DEBUG
            print("❌ [HabitsVM] fetchAllHabitOrderItems failed: \(error)")
            #endif
            return habitOrderItems
        }
    }

    private func dedupe<T>(_ items: [T], id: KeyPath<T, UUID>) -> [T] {
        var seen = Set<UUID>()
        var result: [T] = []
        result.reserveCapacity(items.count)
        for item in items {
            let itemId = item[keyPath: id]
            if seen.insert(itemId).inserted {
                result.append(item)
            }
        }
        return result
    }
}

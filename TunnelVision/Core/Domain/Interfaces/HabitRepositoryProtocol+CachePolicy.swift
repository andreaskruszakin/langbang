import Foundation

public extension HabitRepositoryProtocol {
    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit {
        try await fetchHabit(id: id)
    }

    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] {
        try await fetchHabits(userId: userId)
    }
}

import Foundation

public protocol HabitQueryService: AnyObject, Sendable {
    func fetchHabits() async throws -> [Habit]
}

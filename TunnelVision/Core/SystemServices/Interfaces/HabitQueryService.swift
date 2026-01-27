import Foundation

public protocol HabitQueryService: AnyObject {
    func fetchHabits() async throws -> [Habit]
}

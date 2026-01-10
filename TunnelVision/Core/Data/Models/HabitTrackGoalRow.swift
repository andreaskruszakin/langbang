import Foundation

public struct HabitTrackGoalRow: Codable {
    public let habit_id: UUID
    public let goal_value: Int
    public let goal_unit: String
    
    public init(habit_id: UUID, goal_value: Int, goal_unit: String) {
        self.habit_id = habit_id
        self.goal_value = goal_value
        self.goal_unit = goal_unit
    }
}
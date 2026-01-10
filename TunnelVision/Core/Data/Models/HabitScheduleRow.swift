import Foundation

public struct HabitScheduleRow: Codable {
    public let habit_id: UUID
    public let from_time: String
    public let to_time: String
    
    public init(habit_id: UUID, from_time: String, to_time: String) {
        self.habit_id = habit_id
        self.from_time = from_time
        self.to_time = to_time
    }
}

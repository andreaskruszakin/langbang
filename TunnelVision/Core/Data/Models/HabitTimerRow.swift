import Foundation

public struct HabitTimerRow: Codable {
    public let habit_id: UUID
    public let duration_seconds: Int
    
    public init(habit_id: UUID, duration_seconds: Int) {
        self.habit_id = habit_id
        self.duration_seconds = duration_seconds
    }
}

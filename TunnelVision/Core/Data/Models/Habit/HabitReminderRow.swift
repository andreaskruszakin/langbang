import Foundation

public struct HabitReminderRow: Decodable {
    public let habit_id: UUID
    public let at_time: String
    public let enabled: Bool

    public init(habit_id: UUID, at_time: String, enabled: Bool) {
        self.habit_id = habit_id
        self.at_time = at_time
        self.enabled = enabled
    }
}

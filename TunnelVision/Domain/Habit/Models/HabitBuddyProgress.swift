import Foundation

public struct HabitBuddyProgress: Decodable, Sendable, Equatable {
    public let habitId: UUID
    public let userId: UUID
    public let dayKey: String
    public let completed: Bool

    enum CodingKeys: String, CodingKey {
        case habitId = "habit_id"
        case userId = "user_id"
        case dayKey = "day_key"
        case completed = "completed"
    }

    public init(habitId: UUID, userId: UUID, dayKey: String, completed: Bool) {
        self.habitId = habitId
        self.userId = userId
        self.dayKey = dayKey
        self.completed = completed
    }
}

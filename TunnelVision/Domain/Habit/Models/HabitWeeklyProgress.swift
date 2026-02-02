import Foundation

public struct HabitWeeklyProgress: Sendable, Equatable {
    public let userId: UUID
    public let habitId: UUID
    public let dayKey: String
    
    public init(userId: UUID, habitId: UUID, dayKey: String) {
        self.userId = userId
        self.habitId = habitId
        self.dayKey = dayKey
    }
}

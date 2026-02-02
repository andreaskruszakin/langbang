import Foundation

public struct HabitCompletionRecord: Sendable, Equatable {
    public let id: UUID
    public let habitId: UUID
    public let dateKey: String
    public let completedAt: Date
    
    public init(id: UUID, habitId: UUID, dateKey: String, completedAt: Date) {
        self.id = id
        self.habitId = habitId
        self.dateKey = dateKey
        self.completedAt = completedAt
    }
}

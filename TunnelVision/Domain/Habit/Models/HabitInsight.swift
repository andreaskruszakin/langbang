import Foundation

public struct HabitInsight: Equatable, Sendable, Codable {
    public let text: String
    public let dayKey: String
    public let createdAt: Date

    public init(text: String, dayKey: String, createdAt: Date) {
        self.text = text
        self.dayKey = dayKey
        self.createdAt = createdAt
    }
}

public struct HabitInsightContext: Equatable, Sendable {
    public let habitId: UUID
    public let dayKey: String
    public let habitTitle: String
    public let facts: [String]

    public init(
        habitId: UUID,
        dayKey: String,
        habitTitle: String,
        facts: [String]
    ) {
        self.habitId = habitId
        self.dayKey = dayKey
        self.habitTitle = habitTitle
        self.facts = facts
    }
}

public enum HabitInsightRefreshPolicy: Sendable {
    case useCache
    case forceRefresh
}

import Foundation

public struct HabitTopStat: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let currentRate: Double
    public let previousRate: Double

    public init(
        id: UUID,
        title: String,
        emoji: String,
        currentRate: Double,
        previousRate: Double
    ) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.currentRate = currentRate
        self.previousRate = previousRate
    }
}

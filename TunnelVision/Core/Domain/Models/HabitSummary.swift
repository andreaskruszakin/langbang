import Foundation

public struct HabitSummary: Sendable {
    public let id: UUID
    public let userId: UUID
    public let habitType: HabitType
    public let timezone: String
    public let createdAt: Date
    public let recurrenceFrequency: FrequencyType
    public let recurrenceDays: Set<Int16>
    public let trackGoalValue: Int?
    public let trackGoalUnit: String?

    public init(
        id: UUID,
        userId: UUID,
        habitType: HabitType,
        timezone: String,
        createdAt: Date,
        recurrenceFrequency: FrequencyType,
        recurrenceDays: Set<Int16>,
        trackGoalValue: Int?,
        trackGoalUnit: String?
    ) {
        self.id = id
        self.userId = userId
        self.habitType = habitType
        self.timezone = timezone
        self.createdAt = createdAt
        self.recurrenceFrequency = recurrenceFrequency
        self.recurrenceDays = recurrenceDays
        self.trackGoalValue = trackGoalValue
        self.trackGoalUnit = trackGoalUnit
    }
}

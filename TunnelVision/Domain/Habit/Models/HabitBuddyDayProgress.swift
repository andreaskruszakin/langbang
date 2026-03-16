import Foundation

public struct HabitBuddyDayProgress: Codable, Sendable, Equatable {
    public let habitId: UUID
    public let userId: UUID
    public let dayKey: String
    public let completed: Bool
    public let isSkipped: Bool

    public init(
        habitId: UUID,
        userId: UUID,
        dayKey: String,
        completed: Bool,
        isSkipped: Bool
    ) {
        self.habitId = habitId
        self.userId = userId
        self.dayKey = dayKey
        self.completed = completed
        self.isSkipped = isSkipped
    }

    enum CodingKeys: String, CodingKey {
        case habitId = "habit_id"
        case userId = "user_id"
        case dayKey = "day_key"
        case completed
        case isSkipped = "is_skipped"
    }
}

public struct HabitSharedMomentumSnapshot: Codable, Sendable, Equatable {
    public let momentum: Int
    public let sharedCompletedDayKeys: Set<String>
    public let sharedSkippedDayKeys: Set<String>
    public let participantWeekCompletedDayKeys: [UUID: Set<String>]

    public init(
        momentum: Int,
        sharedCompletedDayKeys: Set<String>,
        sharedSkippedDayKeys: Set<String>,
        participantWeekCompletedDayKeys: [UUID: Set<String>]
    ) {
        self.momentum = momentum
        self.sharedCompletedDayKeys = sharedCompletedDayKeys
        self.sharedSkippedDayKeys = sharedSkippedDayKeys
        self.participantWeekCompletedDayKeys = participantWeekCompletedDayKeys
    }
}

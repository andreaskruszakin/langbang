import ActivityKit
import Foundation

public enum HabitLiveActivityKind: String, Codable, Hashable, Sendable {
    case timer
    case schedule
}

public struct HabitLiveActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public let startDate: Date
        public let endDate: Date
        public let isPaused: Bool

        public init(startDate: Date, endDate: Date, isPaused: Bool = false) {
            self.startDate = startDate
            self.endDate = endDate
            self.isPaused = isPaused
        }
    }

    public let habitId: UUID
    public let habitName: String
    public let emoji: String
    public let kind: HabitLiveActivityKind

    public init(
        habitId: UUID,
        habitName: String,
        emoji: String,
        kind: HabitLiveActivityKind
    ) {
        self.habitId = habitId
        self.habitName = habitName
        self.emoji = emoji
        self.kind = kind
    }
}

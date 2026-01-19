//
//  Habit.swift
//  TunnelVision
//
//  Domain model representing a habit in the app.
//  Maps from PublicSchema.HabitsSelect + related tables via HabitMapper.
//

import Foundation

public struct Habit: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let userId: UUID
    public let title: String
    public let emoji: String
    public let habitType: HabitType
    public let timezone: String
    public let visibility: HabitVisibility
    public let visionGroupId: UUID?
    public let createdAt: Date
    public let updatedAt: Date
    public var cacheMetadata: CacheMetadata?

    // Type-specific data (only one will be populated based on habitType)
    public let schedule: ScheduleData?
    public let timer: TimerData?
    public let trackGoal: TrackGoalData?

    // Recurrence
    public let recurrence: RecurrenceData

    // Reminders
    public let reminders: [ReminderData]

    public init(
        id: UUID,
        userId: UUID,
        title: String,
        emoji: String,
        habitType: HabitType,
        timezone: String,
        visibility: HabitVisibility,
        visionGroupId: UUID?,
        createdAt: Date,
        updatedAt: Date,
        schedule: ScheduleData?,
        timer: TimerData?,
        trackGoal: TrackGoalData?,
        recurrence: RecurrenceData,
        reminders: [ReminderData],
        cacheMetadata: CacheMetadata? = nil
    ) {
        self.id = id
        self.userId = userId
        self.title = title
        self.emoji = emoji
        self.habitType = habitType
        self.timezone = timezone
        self.visibility = visibility
        self.visionGroupId = visionGroupId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.schedule = schedule
        self.timer = timer
        self.trackGoal = trackGoal
        self.recurrence = recurrence
        self.reminders = reminders
        self.cacheMetadata = cacheMetadata
    }

    public static func == (lhs: Habit, rhs: Habit) -> Bool {
        lhs.id == rhs.id &&
        lhs.userId == rhs.userId &&
        lhs.title == rhs.title &&
        lhs.emoji == rhs.emoji &&
        lhs.habitType == rhs.habitType &&
        lhs.timezone == rhs.timezone &&
        lhs.visibility == rhs.visibility &&
        lhs.visionGroupId == rhs.visionGroupId &&
        lhs.createdAt == rhs.createdAt &&
        lhs.updatedAt == rhs.updatedAt &&
        lhs.schedule == rhs.schedule &&
        lhs.timer == rhs.timer &&
        lhs.trackGoal == rhs.trackGoal &&
        lhs.recurrence == rhs.recurrence &&
        lhs.reminders == rhs.reminders
    }
}

// MARK: - Nested Types

public extension Habit {

    enum HabitVisibility: String, Codable, Sendable {
        case `public`
        case `private`
    }

    struct ScheduleData: Codable, Equatable, Sendable {
        public let fromTime: TimeOfDay
        public let toTime: TimeOfDay

        public init(fromTime: TimeOfDay, toTime: TimeOfDay) {
            self.fromTime = fromTime
            self.toTime = toTime
        }
    }

    struct TimerData: Codable, Equatable, Sendable {
        public let durationSeconds: Int

        public init(durationSeconds: Int) {
            self.durationSeconds = durationSeconds
        }
    }

    struct TrackGoalData: Codable, Equatable, Sendable {
        public let goalValue: Int
        public let goalUnit: String

        public init(goalValue: Int, goalUnit: String) {
            self.goalValue = goalValue
            self.goalUnit = goalUnit
        }
    }

    struct RecurrenceData: Codable, Equatable, Sendable {
        public let frequency: FrequencyType
        public let days: Set<Int> // 1=Mon ... 7=Sun

        public static let empty = RecurrenceData(frequency: .none, days: [])

        public init(frequency: FrequencyType, days: Set<Int>) {
            self.frequency = frequency
            self.days = days
        }
    }

    struct ReminderData: Identifiable, Codable, Equatable, Sendable {
        public let id: UUID
        public let atTime: TimeOfDay
        public let enabled: Bool

        public init(id: UUID, atTime: TimeOfDay, enabled: Bool) {
            self.id = id
            self.atTime = atTime
            self.enabled = enabled
        }
    }

    struct TimeOfDay: Codable, Equatable, Sendable {
        public let hour: Int
        public let minute: Int

        public var asString: String {
            String(format: "%02d:%02d:00", hour, minute)
        }

        public init(hour: Int, minute: Int) {
            self.hour = hour
            self.minute = minute
        }

        public init?(from timeString: String) {
            let parts = timeString.split(separator: ":")
            guard parts.count >= 2,
                  let h = Int(parts[0]),
                  let m = Int(parts[1]) else { return nil }
            self.hour = h
            self.minute = m
        }

        public func toDateComponents() -> DateComponents {
            DateComponents(hour: hour, minute: minute)
        }
    }
}

public extension Habit {
    func withoutCacheMetadata() -> Habit {
        var copy = self
        copy.cacheMetadata = nil
        return copy
    }
}

// MARK: - Shared Types (reused from PublicSchema)

public typealias FrequencyType = PublicSchema.FrequencyType
// Note: HabitType is defined in Core/Models/HabitModels.swift

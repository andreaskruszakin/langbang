import Foundation
import Supabase

// View-backed row models for habit queries.
// These unify several redundant internal structs into a single shared data shape.

/// Unified row model representing a habit joined with its occurrence and progress data.
/// Replaces: HabitOccurrenceProgressRow, InProgressRow, HabitFeedRow.
public struct HabitOccurrenceRow: Decodable, Sendable {
    public let habitId: UUID
    public let userId: UUID
    public let title: String?
    public let emoji: String?
    public let habitType: String?
    public let timezone: String?
    public let dayKey: String
    
    // Occurrence data
    public let occurrenceId: UUID?
    public let startAt: Date?
    public let endAt: Date?
    public let updatedAt: Date?
    
    // Progress data
    public let progressId: UUID?
    public let value: Double?
    public let unit: String?
    public let completed: Bool?
    public let isSkipped: Bool?
    public let completedAt: Date?
    public let progressUpdatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case habitId = "habit_id"
        case userId = "user_id"
        case title
        case emoji
        case habitType = "habit_type"
        case timezone
        case dayKey = "day_key"
        
        // Joined occurrence fields
        case occurrenceId = "id"
        case startAt = "start_at"
        case endAt = "end_at"
        case updatedAt = "updated_at"
        
        // Joined progress fields
        case progressId = "progress_id"
        case value
        case unit
        case completed
        case isSkipped = "is_skipped"
        case completedAt = "completed_at"
        case progressUpdatedAt = "progress_updated_at"
    }
    
    /// Manual initializer for cases where we synthesize rows from domain models.
    public init(
        habitId: UUID,
        userId: UUID,
        title: String?,
        emoji: String?,
        habitType: String?,
        timezone: String?,
        dayKey: String,
        occurrenceId: UUID? = nil,
        startAt: Date? = nil,
        endAt: Date? = nil,
        updatedAt: Date? = nil,
        progressId: UUID? = nil,
        value: Double? = nil,
        unit: String? = nil,
        completed: Bool? = nil,
        isSkipped: Bool? = nil,
        completedAt: Date? = nil,
        progressUpdatedAt: Date? = nil
    ) {
        self.habitId = habitId
        self.userId = userId
        self.title = title
        self.emoji = emoji
        self.habitType = habitType
        self.timezone = timezone
        self.dayKey = dayKey
        self.occurrenceId = occurrenceId
        self.startAt = startAt
        self.endAt = endAt
        self.updatedAt = updatedAt
        self.progressId = progressId
        self.value = value
        self.unit = unit
        self.completed = completed
        self.isSkipped = isSkipped
        self.completedAt = completedAt
        self.progressUpdatedAt = progressUpdatedAt
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        // UUIDs
        self.habitId = try container.decode(UUID.self, forKey: .habitId)
        self.userId = try container.decode(UUID.self, forKey: .userId)
        self.occurrenceId = try container.decodeIfPresent(UUID.self, forKey: .occurrenceId)
        self.progressId = try container.decodeIfPresent(UUID.self, forKey: .progressId)
        
        // Strings & Bools
        self.title = try container.decodeIfPresent(String.self, forKey: .title)
        self.emoji = try container.decodeIfPresent(String.self, forKey: .emoji)
        self.habitType = try container.decodeIfPresent(String.self, forKey: .habitType)
        self.timezone = try container.decodeIfPresent(String.self, forKey: .timezone)
        self.dayKey = try container.decode(String.self, forKey: .dayKey)
        self.unit = try container.decodeIfPresent(String.self, forKey: .unit)
        self.completed = try container.decodeIfPresent(Bool.self, forKey: .completed)
        self.isSkipped = try container.decodeIfPresent(Bool.self, forKey: .isSkipped)
        
        // Decimal to Double
        self.value = try container.decodeIfPresent(Double.self, forKey: .value)
        
        // Dates (using standard decoding, assuming ISO8601 handled by decoder strategy)
        self.startAt = try container.decodeIfPresent(Date.self, forKey: .startAt)
        self.endAt = try container.decodeIfPresent(Date.self, forKey: .endAt)
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        self.completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
        self.progressUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .progressUpdatedAt)
    }
}

struct HabitReminderRow: Decodable {
    let id: UUID
    let atTime: String
    let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case atTime = "at_time"
        case enabled
    }
}

struct HabitFullRow: Decodable {
    let id: UUID
    let userId: UUID
    let title: String?
    let emoji: String?
    let habitType: String?
    let timezone: String?
    let visibility: String?
    let visionGroupId: UUID?
    let createdAt: String
    let updatedAt: String
    let scheduleFromTime: String?
    let scheduleToTime: String?
    let timerDurationSeconds: Int32?
    let trackGoalValue: Int32?
    let trackGoalUnit: String?
    let recurrenceFrequency: String?
    let recurrenceDays: [Int16]?
    let reminders: [HabitReminderRow]?

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case title
        case emoji
        case habitType = "habit_type"
        case timezone
        case visibility
        case visionGroupId = "vision_group_id"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case scheduleFromTime = "schedule_from_time"
        case scheduleToTime = "schedule_to_time"
        case timerDurationSeconds = "timer_duration_seconds"
        case trackGoalValue = "track_goal_value"
        case trackGoalUnit = "track_goal_unit"
        case recurrenceFrequency = "recurrence_frequency"
        case recurrenceDays = "recurrence_days"
        case reminders
    }
}

struct HabitBlockRow: Decodable {
    let id: UUID
    let habitId: UUID
    let itemType: String
    let identifiers: AnyJSON
    let active: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case habitId = "habit_id"
        case itemType = "item_type"
        case identifiers
        case active
    }
}

struct HabitFullWithBlocksRow: Decodable {
    let id: UUID
    let userId: UUID
    let title: String?
    let emoji: String?
    let habitType: String?
    let timezone: String?
    let visibility: String?
    let visionGroupId: UUID?
    let createdAt: String
    let updatedAt: String
    let scheduleFromTime: String?
    let scheduleToTime: String?
    let timerDurationSeconds: Int32?
    let trackGoalValue: Int32?
    let trackGoalUnit: String?
    let recurrenceFrequency: String?
    let recurrenceDays: [Int16]?
    let reminders: [HabitReminderRow]?
    let blocks: [HabitBlockRow]

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case title
        case emoji
        case habitType = "habit_type"
        case timezone
        case visibility
        case visionGroupId = "vision_group_id"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case scheduleFromTime = "schedule_from_time"
        case scheduleToTime = "schedule_to_time"
        case timerDurationSeconds = "timer_duration_seconds"
        case trackGoalValue = "track_goal_value"
        case trackGoalUnit = "track_goal_unit"
        case recurrenceFrequency = "recurrence_frequency"
        case recurrenceDays = "recurrence_days"
        case reminders
        case blocks
    }
}
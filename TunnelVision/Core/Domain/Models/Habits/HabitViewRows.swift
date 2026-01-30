import Foundation
import Supabase

// View-backed row models for habit queries.
// Keep these in Domain/Models/Habits for internal use across repositories + mappers.

struct HabitOccurrenceProgressRow: Decodable {
    let id: UUID
    let habitId: UUID
    let userId: UUID
    let dayKey: String
    let startAt: String?
    let endAt: String?
    let updatedAt: String
    let progressId: UUID?
    let value: Decimal?
    let unit: String?
    let completed: Bool?
    let isSkipped: Bool?
    let completedAt: String?
    let progressUpdatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case habitId = "habit_id"
        case userId = "user_id"
        case dayKey = "day_key"
        case startAt = "start_at"
        case endAt = "end_at"
        case updatedAt = "updated_at"
        case progressId = "progress_id"
        case value
        case unit
        case completed
        case isSkipped = "is_skipped"
        case completedAt = "completed_at"
        case progressUpdatedAt = "progress_updated_at"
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

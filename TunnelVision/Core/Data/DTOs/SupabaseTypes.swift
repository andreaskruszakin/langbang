// ============================================================================
// SupabaseTypes.swift — Auto-generated DTOs for Supabase public schema
// ============================================================================
//
// REGENERATE: supabase gen types --lang=swift --project-id yblncmeaawxbltadiaio > SupabaseTypes.swift
//             Then comment out VRlsStatusSelect (uses unsupported NameSelect type).
//
// DATE PARSING: All String dates (created_at, updated_at, etc.) are ISO8601.
//               Use ISO8601DateFormatter with .withFractionalSeconds for decoding.
//
// JSONB FIELDS: stats, identifiers, rules use AnyJSON (Supabase SDK type).
//               Cast to [String: Any] or decode to typed structs in Mappers.
//
// ENUMS: FrequencyType, HabitType, ProgressUnit, FriendStatus can be reused
//        directly in Domain layer—no mapping needed.
//
// CAMELCASE COLUMNS: user_profiles has displayName, phoneNumber, createdAt in DB.
//                    CodingKeys handle the mapping automatically.
// ============================================================================

import Foundation
import Supabase

internal enum GraphqlPublicSchema {
}
internal enum PublicSchema {
  internal enum FrequencyType: String, Codable, Hashable, Sendable {
    case none = "none"
    case daily = "daily"
    case weekdays = "weekdays"
    case weekends = "weekends"
    case weekly = "weekly"
    case custom = "custom"
  }
  internal enum FriendStatus: String, Codable, Hashable, Sendable {
    case pending = "pending"
    case accepted = "accepted"
    case blocked = "blocked"
  }
  internal enum HabitType: String, Codable, Hashable, Sendable {
    case schedule = "schedule"
    case track = "track"
    case timer = "timer"
  }
  internal enum ProgressUnit: String, Codable, Hashable, Sendable {
    case reps = "reps"
    case seconds = "seconds"
    case percent = "percent"
  }
  internal struct BoostsSelect: Codable, Hashable, Sendable {
    internal let boosterId: UUID
    internal let createdAt: String
    internal let dayKey: String
    internal let id: UUID
    internal let userId: UUID
    internal let visionCaptureId: UUID?
    internal let visionId: UUID
    internal enum CodingKeys: String, CodingKey {
      case boosterId = "booster_id"
      case createdAt = "created_at"
      case dayKey = "day_key"
      case id = "id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
      case visionId = "vision_id"
    }
  }
  internal struct BoostsInsert: Codable, Hashable, Sendable {
    internal let boosterId: UUID
    internal let createdAt: String?
    internal let dayKey: String
    internal let id: UUID?
    internal let userId: UUID
    internal let visionCaptureId: UUID?
    internal let visionId: UUID
    internal enum CodingKeys: String, CodingKey {
      case boosterId = "booster_id"
      case createdAt = "created_at"
      case dayKey = "day_key"
      case id = "id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
      case visionId = "vision_id"
    }
  }
  internal struct BoostsUpdate: Codable, Hashable, Sendable {
    internal let boosterId: UUID?
    internal let createdAt: String?
    internal let dayKey: String?
    internal let id: UUID?
    internal let userId: UUID?
    internal let visionCaptureId: UUID?
    internal let visionId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case boosterId = "booster_id"
      case createdAt = "created_at"
      case dayKey = "day_key"
      case id = "id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
      case visionId = "vision_id"
    }
  }
  internal struct CommentsSelect: Codable, Hashable, Sendable {
    internal let commentText: String
    internal let createdAt: String
    internal let id: UUID
    internal let postId: UUID
    internal let userId: UUID
    internal let visionCaptureId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case commentText = "comment_text"
      case createdAt = "created_at"
      case id = "id"
      case postId = "post_id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
    }
  }
  internal struct CommentsInsert: Codable, Hashable, Sendable {
    internal let commentText: String
    internal let createdAt: String?
    internal let id: UUID?
    internal let postId: UUID
    internal let userId: UUID
    internal let visionCaptureId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case commentText = "comment_text"
      case createdAt = "created_at"
      case id = "id"
      case postId = "post_id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
    }
  }
  internal struct CommentsUpdate: Codable, Hashable, Sendable {
    internal let commentText: String?
    internal let createdAt: String?
    internal let id: UUID?
    internal let postId: UUID?
    internal let userId: UUID?
    internal let visionCaptureId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case commentText = "comment_text"
      case createdAt = "created_at"
      case id = "id"
      case postId = "post_id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
    }
  }
  internal struct DeviceTokensSelect: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let id: UUID
    internal let platform: String?
    internal let token: String
    internal let updatedAt: String?
    internal let userId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case id = "id"
      case platform = "platform"
      case token = "token"
      case updatedAt = "updated_at"
      case userId = "user_id"
    }
  }
  internal struct DeviceTokensInsert: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let id: UUID?
    internal let platform: String?
    internal let token: String
    internal let updatedAt: String?
    internal let userId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case id = "id"
      case platform = "platform"
      case token = "token"
      case updatedAt = "updated_at"
      case userId = "user_id"
    }
  }
  internal struct DeviceTokensUpdate: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let id: UUID?
    internal let platform: String?
    internal let token: String?
    internal let updatedAt: String?
    internal let userId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case id = "id"
      case platform = "platform"
      case token = "token"
      case updatedAt = "updated_at"
      case userId = "user_id"
    }
  }
  internal struct FriendsSelect: Codable, Hashable, Sendable {
    internal let addresseeId: UUID
    internal let createdAt: String?
    internal let id: UUID
    internal let requesterId: UUID
    internal let status: FriendStatus
    internal enum CodingKeys: String, CodingKey {
      case addresseeId = "addressee_id"
      case createdAt = "created_at"
      case id = "id"
      case requesterId = "requester_id"
      case status = "status"
    }
  }
  internal struct FriendsInsert: Codable, Hashable, Sendable {
    internal let addresseeId: UUID
    internal let createdAt: String?
    internal let id: UUID?
    internal let requesterId: UUID
    internal let status: FriendStatus?
    internal enum CodingKeys: String, CodingKey {
      case addresseeId = "addressee_id"
      case createdAt = "created_at"
      case id = "id"
      case requesterId = "requester_id"
      case status = "status"
    }
  }
  internal struct FriendsUpdate: Codable, Hashable, Sendable {
    internal let addresseeId: UUID?
    internal let createdAt: String?
    internal let id: UUID?
    internal let requesterId: UUID?
    internal let status: FriendStatus?
    internal enum CodingKeys: String, CodingKey {
      case addresseeId = "addressee_id"
      case createdAt = "created_at"
      case id = "id"
      case requesterId = "requester_id"
      case status = "status"
    }
  }
  internal struct HabitBlocksSelect: Codable, Hashable, Sendable {
    internal let active: Bool
    internal let createdAt: String
    internal let habitId: UUID
    internal let id: UUID
    internal let identifiers: AnyJSON
    internal let itemType: String
    internal let updatedAt: String
    internal enum CodingKeys: String, CodingKey {
      case active = "active"
      case createdAt = "created_at"
      case habitId = "habit_id"
      case id = "id"
      case identifiers = "identifiers"
      case itemType = "item_type"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitBlocksInsert: Codable, Hashable, Sendable {
    internal let active: Bool?
    internal let createdAt: String?
    internal let habitId: UUID
    internal let id: UUID?
    internal let identifiers: AnyJSON
    internal let itemType: String
    internal let updatedAt: String?
    internal enum CodingKeys: String, CodingKey {
      case active = "active"
      case createdAt = "created_at"
      case habitId = "habit_id"
      case id = "id"
      case identifiers = "identifiers"
      case itemType = "item_type"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitBlocksUpdate: Codable, Hashable, Sendable {
    internal let active: Bool?
    internal let createdAt: String?
    internal let habitId: UUID?
    internal let id: UUID?
    internal let identifiers: AnyJSON?
    internal let itemType: String?
    internal let updatedAt: String?
    internal enum CodingKeys: String, CodingKey {
      case active = "active"
      case createdAt = "created_at"
      case habitId = "habit_id"
      case id = "id"
      case identifiers = "identifiers"
      case itemType = "item_type"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitOccurrencesSelect: Codable, Hashable, Sendable {
    internal let dayKey: String
    internal let endAt: String?
    internal let habitId: UUID
    internal let id: UUID
    internal let startAt: String?
    internal let updatedAt: String
    internal enum CodingKeys: String, CodingKey {
      case dayKey = "day_key"
      case endAt = "end_at"
      case habitId = "habit_id"
      case id = "id"
      case startAt = "start_at"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitOccurrencesInsert: Codable, Hashable, Sendable {
    internal let dayKey: String
    internal let endAt: String?
    internal let habitId: UUID
    internal let id: UUID?
    internal let startAt: String?
    internal let updatedAt: String?
    internal enum CodingKeys: String, CodingKey {
      case dayKey = "day_key"
      case endAt = "end_at"
      case habitId = "habit_id"
      case id = "id"
      case startAt = "start_at"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitOccurrencesUpdate: Codable, Hashable, Sendable {
    internal let dayKey: String?
    internal let endAt: String?
    internal let habitId: UUID?
    internal let id: UUID?
    internal let startAt: String?
    internal let updatedAt: String?
    internal enum CodingKeys: String, CodingKey {
      case dayKey = "day_key"
      case endAt = "end_at"
      case habitId = "habit_id"
      case id = "id"
      case startAt = "start_at"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitProgressSelect: Codable, Hashable, Sendable {
    internal let completed: Bool
    internal let completedAt: String?
    internal let id: UUID
    internal let isSkipped: Bool
    internal let occurrenceId: UUID
    internal let unit: ProgressUnit
    internal let updatedAt: String
    internal let value: Decimal
    internal enum CodingKeys: String, CodingKey {
      case completed = "completed"
      case completedAt = "completed_at"
      case id = "id"
      case isSkipped = "is_skipped"
      case occurrenceId = "occurrence_id"
      case unit = "unit"
      case updatedAt = "updated_at"
      case value = "value"
    }
  }
  internal struct HabitProgressInsert: Codable, Hashable, Sendable {
    internal let completed: Bool?
    internal let completedAt: String?
    internal let id: UUID?
    internal let isSkipped: Bool?
    internal let occurrenceId: UUID
    internal let unit: ProgressUnit
    internal let updatedAt: String?
    internal let value: Decimal
    internal enum CodingKeys: String, CodingKey {
      case completed = "completed"
      case completedAt = "completed_at"
      case id = "id"
      case isSkipped = "is_skipped"
      case occurrenceId = "occurrence_id"
      case unit = "unit"
      case updatedAt = "updated_at"
      case value = "value"
    }
  }
  internal struct HabitProgressUpdate: Codable, Hashable, Sendable {
    internal let completed: Bool?
    internal let completedAt: String?
    internal let id: UUID?
    internal let isSkipped: Bool?
    internal let occurrenceId: UUID?
    internal let unit: ProgressUnit?
    internal let updatedAt: String?
    internal let value: Decimal?
    internal enum CodingKeys: String, CodingKey {
      case completed = "completed"
      case completedAt = "completed_at"
      case id = "id"
      case isSkipped = "is_skipped"
      case occurrenceId = "occurrence_id"
      case unit = "unit"
      case updatedAt = "updated_at"
      case value = "value"
    }
  }
  internal struct HabitRecurrenceDaysSelect: Codable, Hashable, Sendable {
    internal let dow: Int16
    internal let habitId: UUID
    internal let updatedAt: String
    internal enum CodingKeys: String, CodingKey {
      case dow = "dow"
      case habitId = "habit_id"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitRecurrenceDaysInsert: Codable, Hashable, Sendable {
    internal let dow: Int16
    internal let habitId: UUID
    internal let updatedAt: String?
    internal enum CodingKeys: String, CodingKey {
      case dow = "dow"
      case habitId = "habit_id"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitRecurrenceDaysUpdate: Codable, Hashable, Sendable {
    internal let dow: Int16?
    internal let habitId: UUID?
    internal let updatedAt: String?
    internal enum CodingKeys: String, CodingKey {
      case dow = "dow"
      case habitId = "habit_id"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitRecurrencesSelect: Codable, Hashable, Sendable {
    internal let frequency: FrequencyType
    internal let habitId: UUID
    internal let rules: AnyJSON?
    internal let updatedAt: String
    internal enum CodingKeys: String, CodingKey {
      case frequency = "frequency"
      case habitId = "habit_id"
      case rules = "rules"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitRecurrencesInsert: Codable, Hashable, Sendable {
    internal let frequency: FrequencyType
    internal let habitId: UUID
    internal let rules: AnyJSON?
    internal let updatedAt: String?
    internal enum CodingKeys: String, CodingKey {
      case frequency = "frequency"
      case habitId = "habit_id"
      case rules = "rules"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitRecurrencesUpdate: Codable, Hashable, Sendable {
    internal let frequency: FrequencyType?
    internal let habitId: UUID?
    internal let rules: AnyJSON?
    internal let updatedAt: String?
    internal enum CodingKeys: String, CodingKey {
      case frequency = "frequency"
      case habitId = "habit_id"
      case rules = "rules"
      case updatedAt = "updated_at"
    }
  }
  internal struct HabitRemindersSelect: Codable, Hashable, Sendable {
    internal let atTime: String
    internal let enabled: Bool
    internal let habitId: UUID
    internal let id: UUID
    internal enum CodingKeys: String, CodingKey {
      case atTime = "at_time"
      case enabled = "enabled"
      case habitId = "habit_id"
      case id = "id"
    }
  }
  internal struct HabitRemindersInsert: Codable, Hashable, Sendable {
    internal let atTime: String
    internal let enabled: Bool?
    internal let habitId: UUID
    internal let id: UUID?
    internal enum CodingKeys: String, CodingKey {
      case atTime = "at_time"
      case enabled = "enabled"
      case habitId = "habit_id"
      case id = "id"
    }
  }
  internal struct HabitRemindersUpdate: Codable, Hashable, Sendable {
    internal let atTime: String?
    internal let enabled: Bool?
    internal let habitId: UUID?
    internal let id: UUID?
    internal enum CodingKeys: String, CodingKey {
      case atTime = "at_time"
      case enabled = "enabled"
      case habitId = "habit_id"
      case id = "id"
    }
  }
  internal struct HabitScheduleSelect: Codable, Hashable, Sendable {
    internal let fromTime: String
    internal let habitId: UUID
    internal let toTime: String
    internal enum CodingKeys: String, CodingKey {
      case fromTime = "from_time"
      case habitId = "habit_id"
      case toTime = "to_time"
    }
  }
  internal struct HabitScheduleInsert: Codable, Hashable, Sendable {
    internal let fromTime: String
    internal let habitId: UUID
    internal let toTime: String
    internal enum CodingKeys: String, CodingKey {
      case fromTime = "from_time"
      case habitId = "habit_id"
      case toTime = "to_time"
    }
  }
  internal struct HabitScheduleUpdate: Codable, Hashable, Sendable {
    internal let fromTime: String?
    internal let habitId: UUID?
    internal let toTime: String?
    internal enum CodingKeys: String, CodingKey {
      case fromTime = "from_time"
      case habitId = "habit_id"
      case toTime = "to_time"
    }
  }
  internal struct HabitTimerSelect: Codable, Hashable, Sendable {
    internal let durationSeconds: Int32
    internal let habitId: UUID
    internal enum CodingKeys: String, CodingKey {
      case durationSeconds = "duration_seconds"
      case habitId = "habit_id"
    }
  }
  internal struct HabitTimerInsert: Codable, Hashable, Sendable {
    internal let durationSeconds: Int32
    internal let habitId: UUID
    internal enum CodingKeys: String, CodingKey {
      case durationSeconds = "duration_seconds"
      case habitId = "habit_id"
    }
  }
  internal struct HabitTimerUpdate: Codable, Hashable, Sendable {
    internal let durationSeconds: Int32?
    internal let habitId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case durationSeconds = "duration_seconds"
      case habitId = "habit_id"
    }
  }
  internal struct HabitTrackGoalSelect: Codable, Hashable, Sendable {
    internal let goalUnit: String
    internal let goalValue: Int32
    internal let habitId: UUID
    internal enum CodingKeys: String, CodingKey {
      case goalUnit = "goal_unit"
      case goalValue = "goal_value"
      case habitId = "habit_id"
    }
  }
  internal struct HabitTrackGoalInsert: Codable, Hashable, Sendable {
    internal let goalUnit: String
    internal let goalValue: Int32
    internal let habitId: UUID
    internal enum CodingKeys: String, CodingKey {
      case goalUnit = "goal_unit"
      case goalValue = "goal_value"
      case habitId = "habit_id"
    }
  }
  internal struct HabitTrackGoalUpdate: Codable, Hashable, Sendable {
    internal let goalUnit: String?
    internal let goalValue: Int32?
    internal let habitId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case goalUnit = "goal_unit"
      case goalValue = "goal_value"
      case habitId = "habit_id"
    }
  }
  internal struct HabitsSelect: Codable, Hashable, Sendable {
    internal let createdAt: String
    internal let emoji: String?
    internal let frequencyType: FrequencyType
    internal let habitType: HabitType?
    internal let id: UUID
    internal let timezone: String?
    internal let title: String?
    internal let updatedAt: String
    internal let userId: UUID
    internal let visibility: String
    internal let visionGroupId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case emoji = "emoji"
      case frequencyType = "frequency_type"
      case habitType = "habit_type"
      case id = "id"
      case timezone = "timezone"
      case title = "title"
      case updatedAt = "updated_at"
      case userId = "user_id"
      case visibility = "visibility"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct HabitsInsert: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let emoji: String?
    internal let frequencyType: FrequencyType?
    internal let habitType: HabitType?
    internal let id: UUID?
    internal let timezone: String?
    internal let title: String?
    internal let updatedAt: String?
    internal let userId: UUID
    internal let visibility: String?
    internal let visionGroupId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case emoji = "emoji"
      case frequencyType = "frequency_type"
      case habitType = "habit_type"
      case id = "id"
      case timezone = "timezone"
      case title = "title"
      case updatedAt = "updated_at"
      case userId = "user_id"
      case visibility = "visibility"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct HabitsUpdate: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let emoji: String?
    internal let frequencyType: FrequencyType?
    internal let habitType: HabitType?
    internal let id: UUID?
    internal let timezone: String?
    internal let title: String?
    internal let updatedAt: String?
    internal let userId: UUID?
    internal let visibility: String?
    internal let visionGroupId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case emoji = "emoji"
      case frequencyType = "frequency_type"
      case habitType = "habit_type"
      case id = "id"
      case timezone = "timezone"
      case title = "title"
      case updatedAt = "updated_at"
      case userId = "user_id"
      case visibility = "visibility"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct LikesSelect: Codable, Hashable, Sendable {
    internal let createdAt: String
    internal let id: UUID
    internal let postId: UUID
    internal let userId: UUID
    internal let visionCaptureId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case id = "id"
      case postId = "post_id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
    }
  }
  internal struct LikesInsert: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let id: UUID?
    internal let postId: UUID
    internal let userId: UUID
    internal let visionCaptureId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case id = "id"
      case postId = "post_id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
    }
  }
  internal struct LikesUpdate: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let id: UUID?
    internal let postId: UUID?
    internal let userId: UUID?
    internal let visionCaptureId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case id = "id"
      case postId = "post_id"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
    }
  }
  internal struct PostsSelect: Codable, Hashable, Sendable {
    internal let createdAt: String
    internal let expiresAt: String?
    internal let id: UUID
    internal let imageUrlBack: String
    internal let imageUrlFront: String?
    internal let userId: UUID
    internal let visionCaptureId: UUID?
    internal let visionId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case expiresAt = "expires_at"
      case id = "id"
      case imageUrlBack = "image_url_back"
      case imageUrlFront = "image_url_front"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
      case visionId = "vision_id"
    }
  }
  internal struct PostsInsert: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let expiresAt: String?
    internal let id: UUID?
    internal let imageUrlBack: String
    internal let imageUrlFront: String?
    internal let userId: UUID
    internal let visionCaptureId: UUID?
    internal let visionId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case expiresAt = "expires_at"
      case id = "id"
      case imageUrlBack = "image_url_back"
      case imageUrlFront = "image_url_front"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
      case visionId = "vision_id"
    }
  }
  internal struct PostsUpdate: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let expiresAt: String?
    internal let id: UUID?
    internal let imageUrlBack: String?
    internal let imageUrlFront: String?
    internal let userId: UUID?
    internal let visionCaptureId: UUID?
    internal let visionId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case expiresAt = "expires_at"
      case id = "id"
      case imageUrlBack = "image_url_back"
      case imageUrlFront = "image_url_front"
      case userId = "user_id"
      case visionCaptureId = "vision_capture_id"
      case visionId = "vision_id"
    }
  }
  internal struct UserProfilesSelect: Codable, Hashable, Sendable {
    internal let createdat: String
    internal let displayname: String?
    internal let id: UUID
    internal let isPremium: Bool?
    internal let phonenumber: String?
    internal let profileImageUrl: String?
    internal let showHabitsOnPublicProfile: Bool?
    internal let stats: AnyJSON?
    internal let username: String
    internal enum CodingKeys: String, CodingKey {
      case createdat = "createdAt"
      case displayname = "displayName"
      case id = "id"
      case isPremium = "is_premium"
      case phonenumber = "phoneNumber"
      case profileImageUrl = "profile_image_url"
      case showHabitsOnPublicProfile = "show_habits_on_public_profile"
      case stats = "stats"
      case username = "username"
    }
  }
  internal struct UserProfilesInsert: Codable, Hashable, Sendable {
    internal let createdat: String?
    internal let displayname: String?
    internal let id: UUID
    internal let isPremium: Bool?
    internal let phonenumber: String?
    internal let profileImageUrl: String?
    internal let showHabitsOnPublicProfile: Bool?
    internal let stats: AnyJSON?
    internal let username: String
    internal enum CodingKeys: String, CodingKey {
      case createdat = "createdAt"
      case displayname = "displayName"
      case id = "id"
      case isPremium = "is_premium"
      case phonenumber = "phoneNumber"
      case profileImageUrl = "profile_image_url"
      case showHabitsOnPublicProfile = "show_habits_on_public_profile"
      case stats = "stats"
      case username = "username"
    }
  }
  internal struct UserProfilesUpdate: Codable, Hashable, Sendable {
    internal let createdat: String?
    internal let displayname: String?
    internal let id: UUID?
    internal let isPremium: Bool?
    internal let phonenumber: String?
    internal let profileImageUrl: String?
    internal let showHabitsOnPublicProfile: Bool?
    internal let stats: AnyJSON?
    internal let username: String?
    internal enum CodingKeys: String, CodingKey {
      case createdat = "createdAt"
      case displayname = "displayName"
      case id = "id"
      case isPremium = "is_premium"
      case phonenumber = "phoneNumber"
      case profileImageUrl = "profile_image_url"
      case showHabitsOnPublicProfile = "show_habits_on_public_profile"
      case stats = "stats"
      case username = "username"
    }
  }
  internal struct UserReportsSelect: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let details: String?
    internal let id: UUID
    internal let reason: String
    internal let reportedUserId: UUID
    internal let reporterId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case details = "details"
      case id = "id"
      case reason = "reason"
      case reportedUserId = "reported_user_id"
      case reporterId = "reporter_id"
    }
  }
  internal struct UserReportsInsert: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let details: String?
    internal let id: UUID?
    internal let reason: String
    internal let reportedUserId: UUID
    internal let reporterId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case details = "details"
      case id = "id"
      case reason = "reason"
      case reportedUserId = "reported_user_id"
      case reporterId = "reporter_id"
    }
  }
  internal struct UserReportsUpdate: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let details: String?
    internal let id: UUID?
    internal let reason: String?
    internal let reportedUserId: UUID?
    internal let reporterId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case details = "details"
      case id = "id"
      case reason = "reason"
      case reportedUserId = "reported_user_id"
      case reporterId = "reporter_id"
    }
  }
  internal struct VisionCapturesSelect: Codable, Hashable, Sendable {
    internal let createdAt: String
    internal let dayKey: String
    internal let id: UUID
    internal let userId: UUID
    internal let visionGroupId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case dayKey = "day_key"
      case id = "id"
      case userId = "user_id"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct VisionCapturesInsert: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let dayKey: String
    internal let id: UUID?
    internal let userId: UUID
    internal let visionGroupId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case dayKey = "day_key"
      case id = "id"
      case userId = "user_id"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct VisionCapturesUpdate: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let dayKey: String?
    internal let id: UUID?
    internal let userId: UUID?
    internal let visionGroupId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case dayKey = "day_key"
      case id = "id"
      case userId = "user_id"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct VisionGroupBlocksSelect: Codable, Hashable, Sendable {
    internal let active: Bool
    internal let createdAt: String
    internal let id: UUID
    internal let identifiers: AnyJSON
    internal let itemType: String
    internal let updatedAt: String
    internal let visionGroupId: UUID
    internal enum CodingKeys: String, CodingKey {
      case active = "active"
      case createdAt = "created_at"
      case id = "id"
      case identifiers = "identifiers"
      case itemType = "item_type"
      case updatedAt = "updated_at"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct VisionGroupBlocksInsert: Codable, Hashable, Sendable {
    internal let active: Bool?
    internal let createdAt: String?
    internal let id: UUID?
    internal let identifiers: AnyJSON
    internal let itemType: String
    internal let updatedAt: String?
    internal let visionGroupId: UUID
    internal enum CodingKeys: String, CodingKey {
      case active = "active"
      case createdAt = "created_at"
      case id = "id"
      case identifiers = "identifiers"
      case itemType = "item_type"
      case updatedAt = "updated_at"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct VisionGroupBlocksUpdate: Codable, Hashable, Sendable {
    internal let active: Bool?
    internal let createdAt: String?
    internal let id: UUID?
    internal let identifiers: AnyJSON?
    internal let itemType: String?
    internal let updatedAt: String?
    internal let visionGroupId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case active = "active"
      case createdAt = "created_at"
      case id = "id"
      case identifiers = "identifiers"
      case itemType = "item_type"
      case updatedAt = "updated_at"
      case visionGroupId = "vision_group_id"
    }
  }
  internal struct VisionGroupsSelect: Codable, Hashable, Sendable {
    internal let createdAt: String
    internal let emoji: String?
    internal let id: UUID
    internal let name: String
    internal let userId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case emoji = "emoji"
      case id = "id"
      case name = "name"
      case userId = "user_id"
    }
  }
  internal struct VisionGroupsInsert: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let emoji: String?
    internal let id: UUID?
    internal let name: String
    internal let userId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case emoji = "emoji"
      case id = "id"
      case name = "name"
      case userId = "user_id"
    }
  }
  internal struct VisionGroupsUpdate: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let emoji: String?
    internal let id: UUID?
    internal let name: String?
    internal let userId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case emoji = "emoji"
      case id = "id"
      case name = "name"
      case userId = "user_id"
    }
  }
  internal struct VHabitsInProgressSelect: Codable, Hashable, Sendable {
    internal let completed: Bool?
    internal let completedAt: String?
    internal let dayKey: String?
    internal let emoji: String?
    internal let endAt: String?
    internal let habitId: UUID?
    internal let habitType: HabitType?
    internal let isSkipped: Bool?
    internal let progressUpdatedAt: String?
    internal let startAt: String?
    internal let timezone: String?
    internal let title: String?
    internal let unit: ProgressUnit?
    internal let updatedAt: String?
    internal let userId: UUID?
    internal let value: Decimal?
    internal enum CodingKeys: String, CodingKey {
      case completed = "completed"
      case completedAt = "completed_at"
      case dayKey = "day_key"
      case emoji = "emoji"
      case endAt = "end_at"
      case habitId = "habit_id"
      case habitType = "habit_type"
      case isSkipped = "is_skipped"
      case progressUpdatedAt = "progress_updated_at"
      case startAt = "start_at"
      case timezone = "timezone"
      case title = "title"
      case unit = "unit"
      case updatedAt = "updated_at"
      case userId = "user_id"
      case value = "value"
    }
  }
  /*
  internal struct VRlsStatusSelect: Codable, Hashable, Sendable {
    internal let relname: NameSelect?
    internal let relrowsecurity: Bool?
    internal enum CodingKeys: String, CodingKey {
      case relname = "relname"
      case relrowsecurity = "relrowsecurity"
    }
  }
  */
}

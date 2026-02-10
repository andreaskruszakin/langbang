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
public enum PublicSchema {
  public enum FrequencyType: String, Codable, Hashable, Sendable {
    case none = "none"
    case daily = "daily"
    case weekdays = "weekdays"
    case weekends = "weekends"
    case weekly = "weekly"
    case custom = "custom"
  }
  public enum FriendStatus: String, Codable, Hashable, Sendable {
    case pending = "pending"
    case accepted = "accepted"
    case blocked = "blocked"
  }
  public enum HabitType: String, Codable, Hashable, Sendable {
    case schedule = "schedule"
    case track = "track"
    case timer = "timer"
  }
  public enum ProgressUnit: String, Codable, Hashable, Sendable {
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
    internal let referralCodeUsed: String?
    internal let status: FriendStatus
    internal enum CodingKeys: String, CodingKey {
      case addresseeId = "addressee_id"
      case createdAt = "created_at"
      case id = "id"
      case requesterId = "requester_id"
      case referralCodeUsed = "referral_code_used"
      case status = "status"
    }
  }
  internal struct FriendsInsert: Codable, Hashable, Sendable {
    internal let addresseeId: UUID
    internal let createdAt: String?
    internal let id: UUID?
    internal let requesterId: UUID
    internal let referralCodeUsed: String?
    internal let status: FriendStatus?
    internal enum CodingKeys: String, CodingKey {
      case addresseeId = "addressee_id"
      case createdAt = "created_at"
      case id = "id"
      case requesterId = "requester_id"
      case referralCodeUsed = "referral_code_used"
      case status = "status"
    }
  }
  internal struct FriendsUpdate: Codable, Hashable, Sendable {
    internal let addresseeId: UUID?
    internal let createdAt: String?
    internal let id: UUID?
    internal let requesterId: UUID?
    internal let referralCodeUsed: String?
    internal let status: FriendStatus?
    internal enum CodingKeys: String, CodingKey {
      case addresseeId = "addressee_id"
      case createdAt = "created_at"
      case id = "id"
      case requesterId = "requester_id"
      case referralCodeUsed = "referral_code_used"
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
    internal let colorHex: String?
    internal let emoji: String?
    internal let id: UUID
    internal let name: String
    internal let userId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case colorHex = "color_hex"
      case emoji = "emoji"
      case id = "id"
      case name = "name"
      case userId = "user_id"
    }
  }
  internal struct VisionGroupsInsert: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let colorHex: String?
    internal let emoji: String?
    internal let id: UUID?
    internal let name: String
    internal let userId: UUID
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case colorHex = "color_hex"
      case emoji = "emoji"
      case id = "id"
      case name = "name"
      case userId = "user_id"
    }
  }
  internal struct VisionGroupsUpdate: Codable, Hashable, Sendable {
    internal let createdAt: String?
    internal let colorHex: String?
    internal let emoji: String?
    internal let id: UUID?
    internal let name: String?
    internal let userId: UUID?
    internal enum CodingKeys: String, CodingKey {
      case createdAt = "created_at"
      case colorHex = "color_hex"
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

// ============================================================================
// Consolidated Manual DTOs
// ============================================================================
// The following structs were originally in HabitViewRows.swift.
// They represent view-optimized or aggregated data shapes.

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

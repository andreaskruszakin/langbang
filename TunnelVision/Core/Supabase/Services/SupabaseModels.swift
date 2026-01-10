import Foundation

// MARK: - Database Enums (Swift)

/// Mirrors public.habits.habit_type
public enum DBHabitType: String, Codable { case schedule, track, timer }

/// Mirrors public.habits.frequency_type
public enum DBFrequencyType: String, Codable { case none, daily, weekdays, weekends, weekly, custom }

// goal_unit in habit_track_goal is plain TEXT in DB; use String everywhere

/// Mirrors public.habit_progress.unit
public enum DBProgressUnit: String, Codable { case reps, seconds, percent }

/// Mirrors public.friends.status
public enum DBFriendStatus: String, Codable { case pending, accepted, blocked, declined }

/// Mirrors public.habits.visibility
public enum DBVisibility: String, Codable { case `private`, `public` }

// MARK: - Core Tables

public struct DBUserProfile: Codable, Identifiable {
    public let id: UUID
    public var displayName: String?
    public var phoneNumber: String?
    public var profile_image_url: String?
    public var createdAt: Date?
    public var username: String
    public var stats: [String: Int]?
    public var show_habits_on_public_profile: Bool?
}

public struct DBHabit: Codable, Identifiable {
    public let id: UUID
    public let user_id: UUID
    public let created_at: Date
    public var title: String?
    public var emoji: String?
    public var frequency_type: DBFrequencyType
    public var habit_type: DBHabitType?
    public var timezone: String?
    public var visibility: DBVisibility?
    public var vision_group_id: UUID?
}

public struct DBHabitRecurrence: Codable, Identifiable {
    public var id: UUID { habit_id }
    public let habit_id: UUID
    public let frequency: DBFrequencyType
    public var rules: [String: AnyCodable]? // optional JSON rules
}

public struct DBHabitRecurrenceDay: Codable {
    public let habit_id: UUID
    public let dow: Int16 // 1=Mon ... 7=Sun
}

public struct DBHabitReminder: Codable, Identifiable {
    public let id: UUID
    public let habit_id: UUID
    public let at_time: String // HH:mm:ss
    public let enabled: Bool
}

public struct DBHabitSchedule: Codable, Identifiable {
    public var id: UUID { habit_id }
    public let habit_id: UUID
    public let from_time: String
    public let to_time: String
}

public struct DBHabitTimer: Codable, Identifiable {
    public var id: UUID { habit_id }
    public let habit_id: UUID
    public let duration_seconds: Int
}

public struct DBHabitTrackGoal: Codable, Identifiable {
    public var id: UUID { habit_id }
    public let habit_id: UUID
    public let goal_value: Int
    public let goal_unit: String
}

public struct HabitOccurrenceRow: Codable, Identifiable {
    public let id: UUID
    public let habit_id: UUID
    public let day_key: String // yyyy-MM-dd
    public let start_at: Date?
    public let end_at: Date?
}

public struct DBHabitProgress: Codable, Identifiable {
    public let id: UUID
    public let occurrence_id: UUID
    public let value: Double
    public let unit: DBProgressUnit
    public let completed: Bool
    public let completed_at: Date?
}

public struct DBPost: Codable, Identifiable {
    public let id: UUID?
    public let user_id: UUID
    public let vision_id: UUID
    public let created_at: Date?
    public let image_url_back: String
    public let image_url_front: String?
    public let expires_at: Date?
    public let vision_capture_id: UUID?
}

public struct DBComment: Codable, Identifiable {
    public let id: UUID?
    public let post_id: UUID
    public let user_id: UUID
    public let comment_text: String
    public let created_at: Date?
    public let vision_capture_id: UUID?
}

public struct DBLike: Codable, Identifiable {
    public let id: UUID?
    public let post_id: UUID
    public let user_id: UUID
    public let created_at: Date?
    public let vision_capture_id: UUID?
}

public struct DBFriend: Codable, Identifiable {
    public let id: UUID?
    public let requester_id: UUID
    public let addressee_id: UUID
    public let status: DBFriendStatus
    public let created_at: Date?
}

public struct FriendshipRow: Codable {
    public let addressee_id: UUID?
    public let requester_id: UUID?
}

public struct DBBoost: Codable, Identifiable {
    public let id: UUID?
    public let vision_id: UUID
    public let user_id: UUID
    public let booster_id: UUID
    public let created_at: Date?
    public let day_key: String
}

public struct DBVisionCapture: Codable, Identifiable {
    public let id: UUID
    public let user_id: UUID
    public let vision_group_id: UUID
    public let day_key: String
    public let created_at: Date?
}

public typealias VisionCaptureModel = DBVisionCapture

// MARK: - Vision Groups
public struct DBVisionGroup: Codable, Identifiable {
    public let id: UUID
    public let user_id: UUID
    public var name: String
    public var emoji: String?
    public let created_at: Date
}

// Helper for JSON rules (Codable wrapper around Any)
public struct AnyCodable: Codable {
    public let value: Any
    public init(_ value: Any) { self.value = value }
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let obj = try? container.decode([String: AnyCodable].self) { self.value = obj.mapValues { $0.value }; return }
        if let arr = try? container.decode([AnyCodable].self) { self.value = arr.map { $0.value }; return }
        if let s = try? container.decode(String.self) { self.value = s; return }
        if let i = try? container.decode(Int.self) { self.value = i; return }
        if let d = try? container.decode(Double.self) { self.value = d; return }
        if let b = try? container.decode(Bool.self) { self.value = b; return }
        self.value = NSNull()
    }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let v as [String: Any]: try container.encode(v.mapValues { AnyCodable($0) })
        case let v as [Any]: try container.encode(v.map { AnyCodable($0) })
        case let v as String: try container.encode(v)
        case let v as Int: try container.encode(v)
        case let v as Double: try container.encode(v)
        case let v as Bool: try container.encode(v)
        default: try container.encodeNil()
        }
    }
}



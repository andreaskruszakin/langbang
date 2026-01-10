import Foundation

public struct HabitStatusRow: Codable {
    public let habit_id: UUID
    public let user_id: UUID
    public let day_key: String
    public let completed: Bool?
    public let start_at: Date?
    
    public init(habit_id: UUID, user_id: UUID, day_key: String, completed: Bool?, start_at: Date?) {
        self.habit_id = habit_id
        self.user_id = user_id
        self.day_key = day_key
        self.completed = completed
        self.start_at = start_at
    }
}

public struct BoostFullRow: Codable {
    public let vision_id: UUID
    public let user_id: UUID
    public let booster_id: UUID
    public let day_key: String
    public let created_at: Date?
    
    public init(vision_id: UUID, user_id: UUID, booster_id: UUID, day_key: String, created_at: Date?) {
        self.vision_id = vision_id
        self.user_id = user_id
        self.booster_id = booster_id
        self.day_key = day_key
        self.created_at = created_at
    }
}

public struct VisionGroupRow: Codable {
    public let id: UUID
    public let user_id: UUID
    public let name: String
    public let emoji: String?
    
    public init(id: UUID, user_id: UUID, name: String, emoji: String?) {
        self.id = id
        self.user_id = user_id
        self.name = name
        self.emoji = emoji
    }
}

public struct CaptureLikeRow: Codable {
    public let vision_capture_id: UUID
    public let user_id: UUID
    
    public init(vision_capture_id: UUID, user_id: UUID) {
        self.vision_capture_id = vision_capture_id
        self.user_id = user_id
    }
}

public struct PostLikeRow: Codable {
    public let post_id: UUID
    public let user_id: UUID
    
    public init(post_id: UUID, user_id: UUID) {
        self.post_id = post_id
        self.user_id = user_id
    }
}

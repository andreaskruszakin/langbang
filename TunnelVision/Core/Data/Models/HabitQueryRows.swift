import Foundation

/// Row types for habit queries used by HabitRepository.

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

public struct HabitPartialRow: Codable {
    public let id: UUID
    public let vision_group_id: UUID?
    
    public init(id: UUID, vision_group_id: UUID?) {
        self.id = id
        self.vision_group_id = vision_group_id
    }
}

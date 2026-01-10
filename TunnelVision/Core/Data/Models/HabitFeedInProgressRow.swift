import Foundation

public struct HabitFeedInProgressRow: Codable, Sendable {
    public let habit_id: UUID
    public let day_key: String
    public let start_at: Date?
    public let end_at: Date?
    public let updated_at: Date?
    public let habits: HabitNested
    public let habit_progress: [ProgressNested]

    public struct HabitNested: Codable, Sendable {
        public let id: UUID
        public let user_id: UUID
        public let title: String?
        public let emoji: String?
        public let habit_type: String?
        public let timezone: String?
        public let updated_at: Date?
        
        public init(id: UUID, user_id: UUID, title: String?, emoji: String?, habit_type: String?, timezone: String?, updated_at: Date?) {
            self.id = id
            self.user_id = user_id
            self.title = title
            self.emoji = emoji
            self.habit_type = habit_type
            self.timezone = timezone
            self.updated_at = updated_at
        }
    }

    public struct ProgressNested: Codable, Sendable {
        public let value: Double?
        public let unit: String?
        public let completed: Bool?
        public let is_skipped: Bool?
        public let completed_at: Date?
        public let updated_at: Date?
        
        public init(value: Double?, unit: String?, completed: Bool?, is_skipped: Bool?, completed_at: Date?, updated_at: Date?) {
            self.value = value
            self.unit = unit
            self.completed = completed
            self.is_skipped = is_skipped
            self.completed_at = completed_at
            self.updated_at = updated_at
        }
    }
    
    public init(
        habit_id: UUID,
        day_key: String,
        start_at: Date?,
        end_at: Date?,
        updated_at: Date?,
        habits: HabitNested,
        habit_progress: [ProgressNested]
    ) {
        self.habit_id = habit_id
        self.day_key = day_key
        self.start_at = start_at
        self.end_at = end_at
        self.updated_at = updated_at
        self.habits = habits
        self.habit_progress = habit_progress
    }
}

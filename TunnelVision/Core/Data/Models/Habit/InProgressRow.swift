import Foundation

public struct InProgressRow: Decodable {
    public let habit_id: UUID
    public let user_id: UUID
    public let title: String?
    public let emoji: String?
    public let habit_type: String?
    public let timezone: String?
    public let day_key: String
    public let start_at: Date?
    public let end_at: Date?
    public let updated_at: Date?
    public let progress_updated_at: Date?
    public let value: Double?
    public let unit: String?
    public let completed: Bool?
    public let is_skipped: Bool?
    public let completed_at: Date?
    
    public init(habit_id: UUID, user_id: UUID, title: String?, emoji: String?, habit_type: String?, timezone: String?, day_key: String, start_at: Date?, end_at: Date?, updated_at: Date?, progress_updated_at: Date?, value: Double?, unit: String?, completed: Bool?, is_skipped: Bool?, completed_at: Date?) {
        self.habit_id = habit_id
        self.user_id = user_id
        self.title = title
        self.emoji = emoji
        self.habit_type = habit_type
        self.timezone = timezone
        self.day_key = day_key
        self.start_at = start_at
        self.end_at = end_at
        self.updated_at = updated_at
        self.progress_updated_at = progress_updated_at
        self.value = value
        self.unit = unit
        self.completed = completed
        self.is_skipped = is_skipped
        self.completed_at = completed_at
    }
}

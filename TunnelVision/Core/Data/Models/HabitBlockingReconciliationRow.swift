import Foundation

public struct HabitBlockingReconciliationRow: Codable, Sendable {
    public let habit_id: UUID
    public let start_at: Date?
    public let day_key: String?
    public let habits: HabitRow
    public let habit_progress: [ProgressRow]?

    public struct HabitRow: Codable, Sendable {
        public let title: String?
        public let emoji: String?
        public let habit_type: String?
        public let habit_timer: TimerRow?
        
        public init(title: String?, emoji: String?, habit_type: String?, habit_timer: TimerRow?) {
            self.title = title
            self.emoji = emoji
            self.habit_type = habit_type
            self.habit_timer = habit_timer
        }
    }

    public struct TimerRow: Codable, Sendable {
        public let duration_seconds: Int
        
        public init(duration_seconds: Int) {
            self.duration_seconds = duration_seconds
        }
    }

    public struct ProgressRow: Codable, Sendable {
        public let completed: Bool?
        public let is_skipped: Bool?
        
        public init(completed: Bool?, is_skipped: Bool?) {
            self.completed = completed
            self.is_skipped = is_skipped
        }
    }
    
    public init(
        habit_id: UUID,
        start_at: Date?,
        day_key: String?,
        habits: HabitRow,
        habit_progress: [ProgressRow]?
    ) {
        self.habit_id = habit_id
        self.start_at = start_at
        self.day_key = day_key
        self.habits = habits
        self.habit_progress = habit_progress
    }
}

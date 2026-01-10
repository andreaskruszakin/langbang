import Foundation

public struct TimerOccurrenceRow: Decodable {
    public let id: UUID
    public let habit_id: UUID
    public let day_key: String
    public let start_at: Date?
    public let habits: HabitInfo
    public let habit_progress: [ProgressInfo]?
    
    public struct HabitInfo: Decodable {
        public let title: String?
        public let habit_type: String
        public let habit_timer: HabitTimerInfo?
    }
    
    public struct HabitTimerInfo: Decodable {
        public let duration_seconds: Int
    }
    
    public struct ProgressInfo: Decodable {
        public let completed: Bool?
        public let is_skipped: Bool?
    }
}

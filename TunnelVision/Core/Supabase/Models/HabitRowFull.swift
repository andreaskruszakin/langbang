import Foundation

// Was HabitRow 
struct HabitRowFull: Codable, Identifiable {
    var id: UUID?
    var user_id: UUID
    var created_at: Date?
    var identity: String
    var action: String
    var days: [Int]?
    var reminder_on: Bool
    var reminder_at: String?
    var title: String?
    var emoji: String?
    var goal_value: Int?
    var goal_unit: String?
    var frequency_type: String?
    var habit_type: String?
    var from_time: String?
    var to_time: String?
    var duration_seconds: Int?
    var goal_enabled: Bool?
    var timezone: String?
}

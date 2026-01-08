import Foundation

struct VisionModel: Codable, Identifiable {
    var id: UUID?
    var user_id: UUID
    var created_at: Date?
    var identity: String
    var action: String
    var days: [Int]? // 1=Mon ... 7=Sun
    var reminder_on: Bool
    var reminder_at: String?

    // New fields for updated schema
    var title: String?
    var emoji: String?
    var goal_value: Int?
    var goal_unit: String?
    var frequency_type: String? // none, daily, weekdays, weekends, weekly, custom
}

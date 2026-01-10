import Foundation

public struct ScheduleHabitRow: Decodable {
    public let id: UUID
    public let title: String?
    public let frequency_type: String?
    public let timezone: String?
    public let fromTime: String?
    public let toTime: String?
    public let recurrenceDays: [Int]
    
    enum CodingKeys: String, CodingKey {
        case id, title, frequency_type, timezone
        case schedule = "habit_schedule"
        case recurrence = "habit_recurrence_days"
    }
    
    /// Nested schedule model matching Supabase embedded select format
    public struct ScheduleEntry: Decodable {
        public let from_time: String
        public let to_time: String
        
        public init(from_time: String, to_time: String) {
            self.from_time = from_time
            self.to_time = to_time
        }
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        frequency_type = try container.decodeIfPresent(String.self, forKey: .frequency_type)
        timezone = try container.decodeIfPresent(String.self, forKey: .timezone)
        
        // Try array of typed schedule entries (Supabase embedded select format)
        if let scheduleArray = try? container.decode([ScheduleEntry].self, forKey: .schedule),
           let first = scheduleArray.first {
            fromTime = first.from_time
            toTime = first.to_time
        }
        // Try single object (one-to-one relationship)
        else if let schedule = try? container.decode(ScheduleEntry.self, forKey: .schedule) {
            fromTime = schedule.from_time
            toTime = schedule.to_time
        }
        // Fallback: try dictionary format
        else if let scheduleArray = try? container.decode([[String: String]].self, forKey: .schedule),
           let first = scheduleArray.first {
            fromTime = first["from_time"]
            toTime = first["to_time"]
        } else {
            fromTime = nil
            toTime = nil
        }
        
        struct RecurrenceRow: Decodable { let dow: Int }
        if let recurrenceArray = try? container.decode([RecurrenceRow].self, forKey: .recurrence) {
            recurrenceDays = recurrenceArray.map { $0.dow }
        } else {
            recurrenceDays = []
        }
    }
}

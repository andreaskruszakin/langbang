import Foundation

public struct InsertOcc: Encodable {
    public let habit_id: String
    public let day_key: String
    public let start_at: String
    public let end_at: String?

    public init(habit_id: String, day_key: String, start_at: String, end_at: String? = nil) {
        self.habit_id = habit_id
        self.day_key = day_key
        self.start_at = start_at
        self.end_at = end_at
    }
}

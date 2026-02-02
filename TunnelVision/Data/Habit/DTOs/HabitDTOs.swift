import Foundation

public struct HabitProgressRow: Decodable {
    public let user_id: UUID
    public let habit_id: UUID
    public let day_key: String
    
    public init(user_id: UUID, habit_id: UUID, day_key: String) {
        self.user_id = user_id
        self.habit_id = habit_id
        self.day_key = day_key
    }
}

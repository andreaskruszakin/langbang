import Foundation

public struct HabitRow: Decodable {
    public let id: UUID
    public let user_id: UUID
    public let title: String?
    public let emoji: String?
    public let habit_type: String?
    public let timezone: String?
    public let vision_group_id: UUID?

    public init(id: UUID, user_id: UUID, title: String?, emoji: String?, habit_type: String?, timezone: String?, vision_group_id: UUID?) {
        self.id = id
        self.user_id = user_id
        self.title = title
        self.emoji = emoji
        self.habit_type = habit_type
        self.timezone = timezone
        self.vision_group_id = vision_group_id
    }
}
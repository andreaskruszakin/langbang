import Foundation

public struct HabitHeaderRow: Codable {
    public let id: UUID
    public let user_id: UUID
    public let title: String?
    public let emoji: String?
    public let vision_group_id: UUID?
    
    public init(id: UUID, user_id: UUID, title: String?, emoji: String?, vision_group_id: UUID?) {
        self.id = id
        self.user_id = user_id
        self.title = title
        self.emoji = emoji
        self.vision_group_id = vision_group_id
    }
}
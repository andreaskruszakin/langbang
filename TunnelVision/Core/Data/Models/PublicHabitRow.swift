import Foundation

public struct PublicHabitRow: Codable {
    public let id: UUID
    public let title: String?
    public let emoji: String?
    public let habit_type: DBHabitType?
    public let frequency_type: DBFrequencyType
    public let vision_group_id: UUID?
    
    public init(id: UUID, title: String?, emoji: String?, habit_type: DBHabitType?, frequency_type: DBFrequencyType, vision_group_id: UUID?) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.habit_type = habit_type
        self.frequency_type = frequency_type
        self.vision_group_id = vision_group_id
    }
}

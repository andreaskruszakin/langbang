import Foundation

public struct HabitVisionGroupRow: Codable {
    public let id: UUID
    public let vision_group_id: UUID?
    
    public init(id: UUID, vision_group_id: UUID?) {
        self.id = id
        self.vision_group_id = vision_group_id
    }
}

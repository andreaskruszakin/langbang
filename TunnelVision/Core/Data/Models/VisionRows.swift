import Foundation

public struct VisionPostLiteRow: Codable {
    public let vision_id: UUID
    public let created_at: Date?
    
    public init(vision_id: UUID, created_at: Date?) {
        self.vision_id = vision_id
        self.created_at = created_at
    }
}

public struct VisionGroupBlockRow: Codable {
    public let vision_group_id: UUID
    public let item_type: String
    public let identifiers: [String]
    public let active: Bool?
    
    public init(vision_group_id: UUID, item_type: String, identifiers: [String], active: Bool?) {
        self.vision_group_id = vision_group_id
        self.item_type = item_type
        self.identifiers = identifiers
        self.active = active
    }
}

import Foundation

public struct VisionGroupBlockRow: Codable {
    public let vision_group_id: String
    public let item_type: String
    public let identifiers: [String]
    public let active: Bool?
    
    public init(vision_group_id: String, item_type: String, identifiers: [String], active: Bool?) {
        self.vision_group_id = vision_group_id
        self.item_type = item_type
        self.identifiers = identifiers
        self.active = active
    }
}
import Foundation

public struct VisionPostLiteRow: Codable {
    public let vision_id: UUID
    public let created_at: Date?
    
    public init(vision_id: UUID, created_at: Date?) {
        self.vision_id = vision_id
        self.created_at = created_at
    }
}
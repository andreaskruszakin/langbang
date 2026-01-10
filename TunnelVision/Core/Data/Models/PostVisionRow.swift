import Foundation

public struct PostVisionRow: Codable {
    public let vision_id: UUID
    public let created_at: Date?
    
    public init(vision_id: UUID, created_at: Date?) {
        self.vision_id = vision_id
        self.created_at = created_at
    }
}

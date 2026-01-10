import Foundation

public struct VisionPostLiteRow: Codable {
    public let vision_id: UUID
    
    public init(vision_id: UUID) {
        self.vision_id = vision_id
    }
}

import Foundation

public struct VisionCaptureRow: Codable, Sendable {
    public let id: UUID
    public let user_id: UUID
    public let vision_group_id: UUID
    public let day_key: String
    public let created_at: Date?

    public init(
        id: UUID,
        user_id: UUID,
        vision_group_id: UUID,
        day_key: String,
        created_at: Date?
    ) {
        self.id = id
        self.user_id = user_id
        self.vision_group_id = vision_group_id
        self.day_key = day_key
        self.created_at = created_at
    }
}

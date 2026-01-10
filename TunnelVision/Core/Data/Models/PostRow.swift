import Foundation

public struct PostRow: Codable, Identifiable {
    public var id: UUID?
    public var user_id: UUID
    public var vision_id: UUID
    public var image_url_back: String
    public var image_url_front: String?
    public var created_at: Date?
    public var vision_capture_id: UUID?
    
    public init(id: UUID? = nil, user_id: UUID, vision_id: UUID, image_url_back: String, image_url_front: String?, created_at: Date?, vision_capture_id: UUID?) {
        self.id = id
        self.user_id = user_id
        self.vision_id = vision_id
        self.image_url_back = image_url_back
        self.image_url_front = image_url_front
        self.created_at = created_at
        self.vision_capture_id = vision_capture_id
    }
}

public struct PostLikeInfo: Codable {
    public let likeCount: Int
    public let isLikedByCurrentUser: Bool
    public init(likeCount: Int, isLikedByCurrentUser: Bool) {
        self.likeCount = likeCount
        self.isLikedByCurrentUser = isLikedByCurrentUser
    }
}
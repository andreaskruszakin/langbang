import Foundation

struct PostRow: Codable, Identifiable {
    var id: UUID?
    var user_id: UUID
    var vision_id: UUID
    var image_url_back: String
    var image_url_front: String
    var caption: String?
    var created_at: Date?
    var is_pinned: Bool?
}

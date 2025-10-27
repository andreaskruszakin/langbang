import Foundation

struct CommentRow: Codable, Identifiable {
    var id: UUID?
    var post_id: UUID
    var user_id: UUID
    var comment_text: String
    var created_at: Date?
}

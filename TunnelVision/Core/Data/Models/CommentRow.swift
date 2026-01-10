import Foundation

public struct CommentRow: Codable, Identifiable {
    public var id: UUID?
    public var post_id: UUID
    public var user_id: UUID
    public var comment_text: String
    public var created_at: Date?
}

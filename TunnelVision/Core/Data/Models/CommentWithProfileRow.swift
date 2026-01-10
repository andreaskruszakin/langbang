import Foundation

public struct CommentWithProfileRow: Codable {
    public let id: UUID
    public let post_id: UUID
    public let user_id: UUID
    public let comment_text: String
    public let created_at: Date?
    public let user_profiles: ProfileRow?

    public struct ProfileRow: Codable {
        public let displayName: String?
        public let username: String?
        public let profile_image_url: String?
        
        public init(displayName: String?, username: String?, profile_image_url: String?) {
            self.displayName = displayName
            self.username = username
            self.profile_image_url = profile_image_url
        }
    }
    
    public init(id: UUID, post_id: UUID, user_id: UUID, comment_text: String, created_at: Date?, user_profiles: ProfileRow?) {
        self.id = id
        self.post_id = post_id
        self.user_id = user_id
        self.comment_text = comment_text
        self.created_at = created_at
        self.user_profiles = user_profiles
    }
}

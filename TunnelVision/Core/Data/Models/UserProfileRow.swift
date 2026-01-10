import Foundation

public struct UserProfileRow: Codable {
    public let id: UUID
    public let username: String
    public let displayName: String
    public let profile_image_url: String?
    public let createdAt: Date?
    public let stats: UserStats?
    public let show_habits_on_public_profile: Bool?
    public let is_premium: Bool?
    
    public init(
        id: UUID,
        username: String,
        displayName: String,
        profile_image_url: String?,
        createdAt: Date? = nil,
        stats: UserStats? = nil,
        show_habits_on_public_profile: Bool? = nil,
        is_premium: Bool? = nil
    ) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.profile_image_url = profile_image_url
        self.createdAt = createdAt
        self.stats = stats
        self.show_habits_on_public_profile = show_habits_on_public_profile
        self.is_premium = is_premium
    }
}

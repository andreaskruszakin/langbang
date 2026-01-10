import Foundation

public struct LeaderboardProfileRow: Codable {
    public let id: UUID
    public let username: String
    public let profile_image_url: String?
    public let stats: UserStats?
    public let is_premium: Bool?
    
    public init(id: UUID, username: String, profile_image_url: String?, stats: UserStats?, is_premium: Bool?) {
        self.id = id
        self.username = username
        self.profile_image_url = profile_image_url
        self.stats = stats
        self.is_premium = is_premium
    }
}

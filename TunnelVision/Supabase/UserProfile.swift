import Foundation

// Making these public ensures they're available throughout the app
public struct UserStats: Codable, Equatable {
    public let activeVisions: Int
    public let identities: Int
    
    public init(activeVisions: Int, identities: Int) {
        self.activeVisions = activeVisions
        self.identities = identities
    }
}

public struct UserProfile: Codable, Equatable {
    public let id: String
    public let username: String
    public let displayName: String
    public let profileImageUrl: String?
    public let createdAt: Date
    public let stats: UserStats

    private enum CodingKeys: String, CodingKey {
        case id
        case username
        case displayName
        case profileImageUrl = "profile_image_url"
        case createdAt
        case stats
    }

    public init(id: String, username: String, displayName: String, profileImageUrl: String?, createdAt: Date, stats: UserStats) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.profileImageUrl = profileImageUrl
        self.createdAt = createdAt
        self.stats = stats
    }
}

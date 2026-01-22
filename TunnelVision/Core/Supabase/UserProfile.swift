import Foundation

public struct UserProfile: Codable, Equatable, Sendable {
    public let id: String
    public let username: String
    public let profileImageUrl: String?
    public let createdAt: Date
    public let stats: UserStats
    public let showHabitsOnPublicProfile: Bool
    public let isPremium: Bool

    private enum CodingKeys: String, CodingKey {
        case id
        case username
        case profileImageUrl = "profile_image_url"
        case createdAt
        case stats
        case showHabitsOnPublicProfile = "show_habits_on_public_profile"
        case isPremium = "is_premium"
    }

    public init(id: String, username: String, profileImageUrl: String?, createdAt: Date, stats: UserStats, showHabitsOnPublicProfile: Bool = true, isPremium: Bool = false) {
        self.id = id
        self.username = username
        self.profileImageUrl = profileImageUrl
        self.createdAt = createdAt
        self.stats = stats
        self.showHabitsOnPublicProfile = showHabitsOnPublicProfile
        self.isPremium = isPremium
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        username = try container.decode(String.self, forKey: .username)
        profileImageUrl = try container.decodeIfPresent(String.self, forKey: .profileImageUrl)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        stats = try container.decode(UserStats.self, forKey: .stats)
        showHabitsOnPublicProfile = try container.decodeIfPresent(Bool.self, forKey: .showHabitsOnPublicProfile) ?? true
        isPremium = try container.decodeIfPresent(Bool.self, forKey: .isPremium) ?? false
    }

    public var displayName: String {
        username
    }

    /// Returns a new profile with updated fields.
    public func updated(
        username: String? = nil,
        profileImageUrl: String? = nil,
        stats: UserStats? = nil,
        showHabitsOnPublicProfile: Bool? = nil,
        isPremium: Bool? = nil
    ) -> UserProfile {
        UserProfile(
            id: self.id,
            username: username ?? self.username,
            profileImageUrl: profileImageUrl ?? self.profileImageUrl,
            createdAt: self.createdAt,
            stats: stats ?? self.stats,
            showHabitsOnPublicProfile: showHabitsOnPublicProfile ?? self.showHabitsOnPublicProfile,
            isPremium: isPremium ?? self.isPremium
        )
    }
    
    /// Returns a new profile with updated stats, preserving all other fields.
    public func copy(withStats newStats: UserStats) -> UserProfile {
        updated(stats: newStats)
    }
}

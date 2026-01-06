import Foundation

// Making these public ensures they're available throughout the app
public struct UserStats: Codable, Equatable {
    public let activeVisions: Int
    public let identities: Int
    public let dayStreak: Int?
    public let habitsDone: Int?
    /// Daily app usage streak - consecutive days of opening the app
    public let loginStreak: Int?
    /// Last date the user opened the app (ISO format: yyyy-MM-dd)
    public let lastLoginDate: String?
    /// Cached percentile rank (Top X%) - nil means not enough data
    public let percentileRank: Int?

    public init(
        activeVisions: Int = 0,
        identities: Int = 0,
        dayStreak: Int? = nil,
        habitsDone: Int? = nil,
        loginStreak: Int? = nil,
        lastLoginDate: String? = nil,
        percentileRank: Int? = nil
    ) {
        self.activeVisions = activeVisions
        self.identities = identities
        self.dayStreak = dayStreak
        self.habitsDone = habitsDone
        self.loginStreak = loginStreak
        self.lastLoginDate = lastLoginDate
        self.percentileRank = percentileRank
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKeys.self)
        func decodeInt(for keys: [String], defaultValue: Int? = nil) -> Int? {
            for key in keys {
                if let codingKey = DynamicCodingKeys(stringValue: key),
                   let value = try? container.decodeIfPresent(Int.self, forKey: codingKey) {
                    return value
                }
            }
            return defaultValue
        }
        func decodeString(for keys: [String]) -> String? {
            for key in keys {
                if let codingKey = DynamicCodingKeys(stringValue: key),
                   let value = try? container.decodeIfPresent(String.self, forKey: codingKey) {
                    return value
                }
            }
            return nil
        }
        self.activeVisions = decodeInt(for: ["activeVisions", "active_visions"], defaultValue: 0) ?? 0
        self.identities = decodeInt(for: ["identities"], defaultValue: 0) ?? 0
        self.dayStreak = decodeInt(for: ["dayStreak", "day_streak"])
        self.habitsDone = decodeInt(for: ["habitsDone", "habits_done"])
        self.loginStreak = decodeInt(for: ["loginStreak", "login_streak"])
        self.lastLoginDate = decodeString(for: ["lastLoginDate", "last_login_date"])
        self.percentileRank = decodeInt(for: ["percentileRank", "percentile_rank"])
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicCodingKeys.self)
        try container.encode(activeVisions, forKey: DynamicCodingKeys(stringValue: "activeVisions")!)
        try container.encode(identities, forKey: DynamicCodingKeys(stringValue: "identities")!)
        if let dayStreak {
            try container.encode(dayStreak, forKey: DynamicCodingKeys(stringValue: "dayStreak")!)
        }
        if let habitsDone {
            try container.encode(habitsDone, forKey: DynamicCodingKeys(stringValue: "habitsDone")!)
        }
        if let loginStreak {
            try container.encode(loginStreak, forKey: DynamicCodingKeys(stringValue: "loginStreak")!)
        }
        if let lastLoginDate {
            try container.encode(lastLoginDate, forKey: DynamicCodingKeys(stringValue: "lastLoginDate")!)
        }
        if let percentileRank {
            try container.encode(percentileRank, forKey: DynamicCodingKeys(stringValue: "percentileRank")!)
        }
    }
}

private struct DynamicCodingKeys: CodingKey {
    var stringValue: String
    init?(stringValue: String) { self.stringValue = stringValue }
    var intValue: Int? { nil }
    init?(intValue: Int) { return nil }
}

public struct UserProfile: Codable, Equatable {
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

    public init(id: String, username: String, displayName: String? = nil, profileImageUrl: String?, createdAt: Date, stats: UserStats, showHabitsOnPublicProfile: Bool = true, isPremium: Bool = false) {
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
}

import Foundation

// Making these public ensures they're available throughout the app
public struct UserStats: Codable, Equatable {
    public let activeVisions: Int
    public let identities: Int
    public let dayStreak: Int?
    public let habitsDone: Int?

    public init(
        activeVisions: Int = 0,
        identities: Int = 0,
        dayStreak: Int? = nil,
        habitsDone: Int? = nil
    ) {
        self.activeVisions = activeVisions
        self.identities = identities
        self.dayStreak = dayStreak
        self.habitsDone = habitsDone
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
        self.activeVisions = decodeInt(for: ["activeVisions", "active_visions"], defaultValue: 0) ?? 0
        self.identities = decodeInt(for: ["identities"], defaultValue: 0) ?? 0
        self.dayStreak = decodeInt(for: ["dayStreak", "day_streak"])
        self.habitsDone = decodeInt(for: ["habitsDone", "habits_done"])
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
    public let displayName: String
    public let profileImageUrl: String?
    public let createdAt: Date
    public let stats: UserStats
    public let showHabitsOnPublicProfile: Bool

    private enum CodingKeys: String, CodingKey {
        case id
        case username
        case displayName
        case profileImageUrl = "profile_image_url"
        case createdAt
        case stats
        case showHabitsOnPublicProfile = "show_habits_on_public_profile"
    }

    public init(id: String, username: String, displayName: String, profileImageUrl: String?, createdAt: Date, stats: UserStats, showHabitsOnPublicProfile: Bool = true) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.profileImageUrl = profileImageUrl
        self.createdAt = createdAt
        self.stats = stats
        self.showHabitsOnPublicProfile = showHabitsOnPublicProfile
    }
}

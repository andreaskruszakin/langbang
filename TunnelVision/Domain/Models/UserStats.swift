import Foundation

public struct UserStats: Codable, Equatable, Sendable {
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
    
    /// Returns a new stats object with updated login info, preserving other metrics.
    public func copy(withLoginStreak newStreak: Int, lastLoginDate newDate: String) -> UserStats {
        UserStats(
            activeVisions: self.activeVisions,
            identities: self.identities,
            dayStreak: self.dayStreak,
            habitsDone: self.habitsDone,
            loginStreak: newStreak,
            lastLoginDate: newDate,
            percentileRank: self.percentileRank
        )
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

import Foundation
import Supabase

struct UserStatsDTO: Codable {
    let activeVisions: Int
    let identities: Int
    let dayStreak: Int?
    let habitsDone: Int?
    let loginStreak: Int?
    let lastLoginDate: String?
    let percentileRank: Int?

    init(from domain: UserStats) {
        self.activeVisions = domain.activeVisions
        self.identities = domain.identities
        self.dayStreak = domain.dayStreak
        self.habitsDone = domain.habitsDone
        self.loginStreak = domain.loginStreak
        self.lastLoginDate = domain.lastLoginDate
        self.percentileRank = domain.percentileRank
    }

    func toDomain() -> UserStats {
        UserStats(
            activeVisions: activeVisions,
            identities: identities,
            dayStreak: dayStreak,
            habitsDone: habitsDone,
            loginStreak: loginStreak,
            lastLoginDate: lastLoginDate,
            percentileRank: percentileRank
        )
    }

    init(from decoder: Decoder) throws {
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

    func encode(to encoder: Encoder) throws {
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

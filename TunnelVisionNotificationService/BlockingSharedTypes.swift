import Foundation

// ⚠️  These types MUST match the private counterparts in
//     `TunnelVisionMonitor/DeviceActivityMonitorExtension.swift`.
//     Any schema change there must be mirrored here or shields will diverge
//     between the DeviceActivityMonitor and this Notification Service Extension.

// MARK: - App Group Storage Keys

enum BlockingStorageKeys {
    static let appGroupId = "group.com.davidpukha.TunnelVision"

    static let scheduledHabitBlocks = "scheduledHabitBlocks"
    static let activeTimers = "activeTimers"
    static let persistentLimitBlocks = "limits.persistentLimitBlocks"
    static let activeDailyLimitBlocks = "limits.activeDailyLimitBlocks"
    static let temporaryAccessGrants = "limits.temporaryAccessGrants"
}

// MARK: - Codable Models

struct ScheduledBlockData: Codable, Identifiable {
    enum Source: String, Codable {
        case habit
        case limit
    }

    let id: UUID
    let habitName: String
    let habitEmoji: String
    let visionGroupId: UUID?
    let startHour: Int
    let startMinute: Int
    let endHour: Int
    let endMinute: Int
    let recurrenceDays: Set<Int>
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]
    let source: Source

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        habitName = try container.decode(String.self, forKey: .habitName)
        habitEmoji = try container.decode(String.self, forKey: .habitEmoji)
        visionGroupId = try container.decodeIfPresent(UUID.self, forKey: .visionGroupId)
        startHour = try container.decode(Int.self, forKey: .startHour)
        startMinute = try container.decode(Int.self, forKey: .startMinute)
        endHour = try container.decode(Int.self, forKey: .endHour)
        endMinute = try container.decode(Int.self, forKey: .endMinute)
        recurrenceDays = try container.decode(Set<Int>.self, forKey: .recurrenceDays)
        appTokens = try container.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try container.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
        webDomainTokens = try container.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
        source = try container.decodeIfPresent(Source.self, forKey: .source) ?? .habit
    }
}

struct PersistedTimer: Codable {
    let habitId: String
    let habitName: String
    let habitEmoji: String
    let startAt: Date
    let durationSeconds: Int
    let appTokens: [String]
    let categoryTokens: [String]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        habitId = try container.decode(String.self, forKey: .habitId)
        habitName = try container.decode(String.self, forKey: .habitName)
        habitEmoji = try container.decode(String.self, forKey: .habitEmoji)
        startAt = try container.decode(Date.self, forKey: .startAt)
        durationSeconds = try container.decode(Int.self, forKey: .durationSeconds)
        appTokens = try container.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try container.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
    }
}

struct TemporaryAccessGrantData: Codable, Identifiable {
    let id: UUID
    let requestedApplicationToken: String?
    let requestedCategoryToken: String?
    let expiry: Date

    var isActive: Bool { expiry > .now }
}

struct PersistentLimitBlockData: Codable {
    let id: UUID
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]

    enum CodingKeys: String, CodingKey {
        case id, appTokens, categoryTokens, webDomainTokens
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        appTokens = try c.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try c.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
        webDomainTokens = try c.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
    }
}

struct ActiveDailyLimitBlockData: Codable, Identifiable {
    let id: UUID
    let appTokens: [String]
    let categoryTokens: [String]
    let webDomainTokens: [String]
    let expiry: Date

    var isActive: Bool { expiry > .now }

    enum CodingKeys: String, CodingKey {
        case id, appTokens, categoryTokens, webDomainTokens, expiry
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        appTokens = try c.decodeIfPresent([String].self, forKey: .appTokens) ?? []
        categoryTokens = try c.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
        webDomainTokens = try c.decodeIfPresent([String].self, forKey: .webDomainTokens) ?? []
        expiry = try c.decode(Date.self, forKey: .expiry)
    }
}

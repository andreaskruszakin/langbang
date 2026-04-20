import Foundation

public struct BlockedAppInfo: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let appName: String
    public let appIconName: String?
    public let activeDays: Set<Weekday>
    /// Base64-encoded FamilyControls application tokens
    public let appTokens: [String]
    /// Base64-encoded FamilyControls category tokens
    public let categoryTokens: [String]
    /// Base64-encoded FamilyControls web domain tokens
    public let webDomainTokens: [String]

    public init(
        id: UUID,
        appName: String,
        appIconName: String?,
        activeDays: Set<Weekday> = Set(Weekday.allCases),
        appTokens: [String] = [],
        categoryTokens: [String] = [],
        webDomainTokens: [String] = []
    ) {
        self.id = id
        self.appName = appName
        self.appIconName = appIconName
        self.activeDays = activeDays
        self.appTokens = appTokens
        self.categoryTokens = categoryTokens
        self.webDomainTokens = webDomainTokens
    }
}

public struct FocusSchedule: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let emoji: String
    public let blockedApps: [BlockedAppInfo]
    public let startTime: DateComponents
    public let endTime: DateComponents
    public let activeDays: Set<Weekday>
    public let isActive: Bool

    public init(
        id: UUID, name: String, emoji: String, blockedApps: [BlockedAppInfo],
        startTime: DateComponents, endTime: DateComponents,
        activeDays: Set<Weekday>, isActive: Bool
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.blockedApps = blockedApps
        self.startTime = startTime
        self.endTime = endTime
        self.activeDays = activeDays
        self.isActive = isActive
    }
}

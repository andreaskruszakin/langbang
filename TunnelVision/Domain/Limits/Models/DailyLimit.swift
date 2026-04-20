import Foundation

public struct DailyLimit: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let appName: String
    public let appIconName: String?
    public let minutesPerDay: Int
    public let activeDays: Set<Weekday>
    /// Base64-encoded FamilyControls application tokens
    public let appTokens: [String]
    /// Base64-encoded FamilyControls category tokens
    public let categoryTokens: [String]
    /// Base64-encoded FamilyControls web domain tokens
    public let webDomainTokens: [String]

    public init(id: UUID, appName: String, appIconName: String?, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String] = [], categoryTokens: [String] = [], webDomainTokens: [String] = []) {
        self.id = id
        self.appName = appName
        self.appIconName = appIconName
        self.minutesPerDay = minutesPerDay
        self.activeDays = activeDays
        self.appTokens = appTokens
        self.categoryTokens = categoryTokens
        self.webDomainTokens = webDomainTokens
    }
}

import Foundation

/// Data structure for persisted timer state (for cold launch recovery)
public struct PersistedTimer: Codable {
    public let habitId: String
    public let habitName: String
    public let habitEmoji: String
    public let startAt: Date
    public let durationSeconds: Int
    public let appTokens: [String]
    public let categoryTokens: [String]

    public init(
        habitId: String,
        habitName: String,
        habitEmoji: String,
        startAt: Date,
        durationSeconds: Int,
        appTokens: [String] = [],
        categoryTokens: [String] = []
    ) {
        self.habitId = habitId
        self.habitName = habitName
        self.habitEmoji = habitEmoji
        self.startAt = startAt
        self.durationSeconds = durationSeconds
        self.appTokens = appTokens
        self.categoryTokens = categoryTokens
    }
}

public protocol PersistedTimerRepositoryProtocol: AnyObject {
    func save(_ timer: PersistedTimer)
    func remove(habitId: UUID)
    func getActiveTimers() -> [PersistedTimer]
    func getValidActiveTimers() -> [PersistedTimer]
    func clearAll()
}

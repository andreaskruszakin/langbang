import Foundation

public struct HabitSettingsRow: Codable, Sendable {
    public let id: UUID
    public let timezone: String?
    public let habit_type: String?

    public init(id: UUID, timezone: String?, habit_type: String?) {
        self.id = id
        self.timezone = timezone
        self.habit_type = habit_type
    }
}

import Foundation

public struct HabitProgressRow: Codable {
    public let user_id: UUID
    public let completed: Bool

    public init(user_id: UUID, completed: Bool) {
        self.user_id = user_id
        self.completed = completed
    }
}
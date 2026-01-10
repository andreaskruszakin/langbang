import Foundation

public struct HabitBlockConfigRow: Codable {
    public let habit_id: UUID
    public let item_type: String
    public let identifiers: [String]
    public let active: Bool?

    public init(habit_id: UUID, item_type: String, identifiers: [String], active: Bool?) {
        self.habit_id = habit_id
        self.item_type = item_type
        self.identifiers = identifiers
        self.active = active
    }
}

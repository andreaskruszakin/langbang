import Foundation

public struct HabitRecurrenceRow: Decodable {
    public let habit_id: UUID
    public let frequency: String

    public init(habit_id: UUID, frequency: String) {
        self.habit_id = habit_id
        self.frequency = frequency
    }
}

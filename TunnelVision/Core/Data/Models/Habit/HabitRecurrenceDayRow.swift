import Foundation
import Supabase

public struct HabitRecurrenceDayRow: Decodable, Identifiable {
    public var id = UUID() // This row doesn't have an 'id' directly from DB, so generate one
    public let habit_id: UUID
    public let dow: Int16

    public init(habit_id: UUID, dow: Int16) {
        self.habit_id = habit_id
        self.dow = dow
    }
}

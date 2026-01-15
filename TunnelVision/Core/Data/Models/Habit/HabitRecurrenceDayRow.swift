import Foundation
import Supabase

public struct HabitRecurrenceDayRow: Decodable, Identifiable {
    public var id = UUID() // Generated client-side, not from DB
    public let habit_id: UUID
    public let dow: Int16
    
    // Exclude 'id' from decoding - it's generated client-side
    private enum CodingKeys: String, CodingKey {
        case habit_id, dow
    }

    public init(habit_id: UUID, dow: Int16) {
        self.habit_id = habit_id
        self.dow = dow
    }
}

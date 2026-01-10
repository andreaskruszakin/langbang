import Foundation
import Supabase

public struct HabitRecurrenceMetaRow: Decodable, Identifiable {
    public let id: UUID
    public let frequency_type: DBFrequencyType
    public let created_at: Date?

    public init(id: UUID, frequency_type: DBFrequencyType, created_at: Date?) {
        self.id = id
        self.frequency_type = frequency_type
        self.created_at = created_at
    }
}

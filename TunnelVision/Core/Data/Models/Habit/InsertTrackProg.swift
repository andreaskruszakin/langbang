import Foundation

public struct InsertTrackProg: Encodable {
    public let occurrence_id: String
    public let value: Double
    public let unit: String
    public let completed: Bool
    public let is_skipped: Bool
    public let completed_at: String?

    public init(occurrence_id: String, value: Double, unit: String, completed: Bool, is_skipped: Bool, completed_at: String?) {
        self.occurrence_id = occurrence_id
        self.value = value
        self.unit = unit
        self.completed = completed
        self.is_skipped = is_skipped
        self.completed_at = completed_at
    }
}

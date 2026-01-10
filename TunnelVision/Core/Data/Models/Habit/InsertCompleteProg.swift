import Foundation

public struct InsertCompleteProg: Encodable {
    public let occurrence_id: String
    public let value: Double
    public let unit: String
    public let completed: Bool
    public let completed_at: String

    public init(occurrence_id: String, value: Double, unit: String, completed: Bool, completed_at: String) {
        self.occurrence_id = occurrence_id
        self.value = value
        self.unit = unit
        self.completed = completed
        self.completed_at = completed_at
    }
}

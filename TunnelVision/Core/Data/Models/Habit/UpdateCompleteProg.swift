import Foundation

public struct UpdateCompleteProg: Encodable {
    public let value: Double?
    public let unit: String?
    public let completed: Bool?
    public let completed_at: String?

    public init(value: Double?, unit: String?, completed: Bool?, completed_at: String?) {
        self.value = value
        self.unit = unit
        self.completed = completed
        self.completed_at = completed_at
    }
}

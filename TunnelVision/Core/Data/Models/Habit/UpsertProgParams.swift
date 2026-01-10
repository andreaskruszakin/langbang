import Foundation

public struct UpsertProgParams: Encodable {
    public let p_habit_id: String
    public let p_day_key: String
    public let p_value: Double
    public let p_unit: String
    public let p_completed: Bool

    public init(p_habit_id: String, p_day_key: String, p_value: Double, p_unit: String, p_completed: Bool) {
        self.p_habit_id = p_habit_id
        self.p_day_key = p_day_key
        self.p_value = p_value
        self.p_unit = p_unit
        self.p_completed = p_completed
    }
}

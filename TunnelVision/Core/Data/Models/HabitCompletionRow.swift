import Foundation

public struct HabitCompletionRow: Codable {
    public let day_key: String
    
    public init(day_key: String) {
        self.day_key = day_key
    }
}

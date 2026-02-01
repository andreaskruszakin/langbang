import Foundation

public struct HabitSkip: Sendable, Codable, Equatable {
    public let dayKey: String
    
    public init(dayKey: String) {
        self.dayKey = dayKey
    }
}

import Foundation

public struct HabitCompletion: Sendable, Codable, Equatable {
    public let dayKey: String
    
    public init(dayKey: String) {
        self.dayKey = dayKey
    }
}

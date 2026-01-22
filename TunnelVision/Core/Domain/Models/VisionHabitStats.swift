import Foundation

public struct VisionHabitStats: Sendable, Codable, Equatable {
    public let habitCount: Int
    
    public init(habitCount: Int) {
        self.habitCount = habitCount
    }
}

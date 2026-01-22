import Foundation

public struct HabitStats: Sendable, Codable, Equatable {
    public let habitsDoneToday: Int
    
    public init(habitsDoneToday: Int) {
        self.habitsDoneToday = habitsDoneToday
    }
}

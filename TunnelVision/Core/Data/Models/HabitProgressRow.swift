import Foundation

public struct HabitProgressRow: Codable {
    public let id: UUID
    
    public init(id: UUID) {
        self.id = id
    }
}
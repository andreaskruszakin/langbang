import Foundation

/// Represents the completion stats for a specific calendar day.
public struct DayProgress: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let dayKey: String
    public let total: Int
    public let completed: Int

    public init(id: UUID = UUID(), dayKey: String, total: Int, completed: Int) {
        self.id = id
        self.dayKey = dayKey
        self.total = max(0, total)
        self.completed = max(0, min(self.total, completed))
    }

    public var fraction: Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(completed) / Double(total)))
    }

    public var isEmpty: Bool { total == 0 }
    public var isComplete: Bool { !isEmpty && completed >= total }
}
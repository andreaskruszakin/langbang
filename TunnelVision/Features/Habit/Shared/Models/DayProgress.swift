import Foundation

/// Represents the completion stats for a specific calendar day.
struct DayProgress: Identifiable, Equatable, Codable, Sendable {
    let id: UUID
    let dayKey: String
    let total: Int
    let completed: Int

    init(id: UUID = UUID(), dayKey: String, total: Int, completed: Int) {
        self.id = id
        self.dayKey = dayKey
        self.total = max(0, total)
        self.completed = max(0, min(self.total, completed))
    }

    var fraction: Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(completed) / Double(total)))
    }

    var isEmpty: Bool { total == 0 }
    var isComplete: Bool { !isEmpty && completed >= total }
}


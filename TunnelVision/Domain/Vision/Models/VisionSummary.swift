import Foundation

/// Domain model representing a summary of a vision's progress.
/// Used for displaying vision status in dashboards and profiles.
public struct VisionSummary: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let completed: Int
    public let total: Int

    public init(id: UUID, title: String, emoji: String, completed: Int, total: Int) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.completed = completed
        self.total = total
    }

    public var progressRatio: Double {
        guard total > 0 else { return 0 }
        return min(max(Double(completed) / Double(total), 0), 1)
    }

    public var progressText: String {
        "\(completed)/\(total) habits"
    }
}

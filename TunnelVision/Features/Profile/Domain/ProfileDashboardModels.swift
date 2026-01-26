import Foundation

public struct ProfileVisionSummary: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String
    public let completed: Int
    public let total: Int

    public var progressRatio: Double {
        guard total > 0 else { return 0 }
        return min(max(Double(completed) / Double(total), 0), 1)
    }

    public var progressText: String {
        "\(completed)/\(total) habits"
    }
}

public struct ProfileSetupItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let emoji: String
    public let title: String
    public let subtitle: String
    public let habitType: HabitType?
}

public struct ProfileSetupGroup: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let emoji: String?
    public let items: [ProfileSetupItem]
}

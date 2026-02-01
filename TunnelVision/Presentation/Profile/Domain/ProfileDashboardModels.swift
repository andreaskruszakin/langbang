import Foundation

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

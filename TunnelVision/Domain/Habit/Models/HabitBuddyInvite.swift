import Foundation

public enum HabitBuddyInviteStatus: String, Codable, Sendable {
    case pending
    case accepted
    case declined
    case canceled
}

public struct HabitBuddyInvite: Identifiable, Codable, Sendable {
    public let id: UUID
    public let habitId: UUID
    public let habitTitle: String
    public let inviterUserId: UUID
    public let inviterUsername: String
    public let inviterDisplayName: String
    public let inviterAvatarURL: URL?
    public let inviterIsPremium: Bool
    public let status: HabitBuddyInviteStatus
    public let createdAt: Date

    public var inviterResolvedName: String {
        let trimmed = inviterDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? inviterUsername : trimmed
    }

    public init(
        id: UUID,
        habitId: UUID,
        habitTitle: String,
        inviterUserId: UUID,
        inviterUsername: String,
        inviterDisplayName: String,
        inviterAvatarURL: URL?,
        inviterIsPremium: Bool,
        status: HabitBuddyInviteStatus,
        createdAt: Date
    ) {
        self.id = id
        self.habitId = habitId
        self.habitTitle = habitTitle
        self.inviterUserId = inviterUserId
        self.inviterUsername = inviterUsername
        self.inviterDisplayName = inviterDisplayName
        self.inviterAvatarURL = inviterAvatarURL
        self.inviterIsPremium = inviterIsPremium
        self.status = status
        self.createdAt = createdAt
    }
}

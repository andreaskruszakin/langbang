import Foundation

public struct SenderHabit: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let emoji: String
    public let name: String
    public let subtitle: String
    public let isCompleted: Bool

    public init(id: UUID, emoji: String, name: String, subtitle: String, isCompleted: Bool) {
        self.id = id
        self.emoji = emoji
        self.name = name
        self.subtitle = subtitle
        self.isCompleted = isCompleted
    }
}

public struct UnlockRequest: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public let senderName: String
    public let senderUsername: String
    public let senderAvatarURL: String?
    public let timeRequested: Int
    public let plea: String
    public let date: Date
    public let direction: Direction
    public var status: Status
    public let senderHabits: [SenderHabit]

    public enum Direction: Equatable, Hashable, Sendable {
        case incoming
        case outgoing
    }

    public enum Status: String, Equatable, Hashable, Sendable {
        case pending
        case approved
        case denied
    }

    public init(
        id: UUID, senderName: String, senderUsername: String, senderAvatarURL: String?,
        timeRequested: Int, plea: String, date: Date, direction: Direction,
        status: Status, senderHabits: [SenderHabit]
    ) {
        self.id = id
        self.senderName = senderName
        self.senderUsername = senderUsername
        self.senderAvatarURL = senderAvatarURL
        self.timeRequested = timeRequested
        self.plea = plea
        self.date = date
        self.direction = direction
        self.status = status
        self.senderHabits = senderHabits
    }
}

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
    public let senderId: String
    public let senderName: String
    public let senderUsername: String
    public let senderAvatarURL: String?
    public let requestedApplicationToken: String?
    public let requestedCategoryToken: String?
    public let timeRequested: Int
    public let plea: String
    public let responseMessage: String?
    public let date: Date
    /// When the request was approved/denied. Nil if still pending. Used to calculate access window start.
    public let approvedAt: Date?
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
        id: UUID, senderId: String, senderName: String, senderUsername: String, senderAvatarURL: String?,
        requestedApplicationToken: String? = nil, requestedCategoryToken: String? = nil,
        timeRequested: Int, plea: String, responseMessage: String? = nil, date: Date,
        approvedAt: Date? = nil, direction: Direction, status: Status, senderHabits: [SenderHabit]
    ) {
        self.id = id
        self.senderId = senderId
        self.senderName = senderName
        self.senderUsername = senderUsername
        self.senderAvatarURL = senderAvatarURL
        self.requestedApplicationToken = requestedApplicationToken
        self.requestedCategoryToken = requestedCategoryToken
        self.timeRequested = timeRequested
        self.plea = plea
        self.responseMessage = responseMessage
        self.date = date
        self.approvedAt = approvedAt
        self.direction = direction
        self.status = status
        self.senderHabits = senderHabits
    }
}

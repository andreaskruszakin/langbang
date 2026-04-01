import Foundation

public struct UserReport: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let reporterId: UUID
    public let reportedUserId: UUID
    public let reason: String
    public let details: String?
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        reporterId: UUID,
        reportedUserId: UUID,
        reason: String,
        details: String?,
        createdAt: Date = Date.now
    ) {
        self.id = id
        self.reporterId = reporterId
        self.reportedUserId = reportedUserId
        self.reason = reason
        self.details = details
        self.createdAt = createdAt
    }
}

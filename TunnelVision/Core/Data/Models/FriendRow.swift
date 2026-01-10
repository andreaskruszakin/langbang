import Foundation

public struct FriendRow: Codable, Sendable {
    public let id: UUID?
    public let requester_id: UUID
    public let addressee_id: UUID
    public let status: String
    public let created_at: Date?

    public init(
        id: UUID?,
        requester_id: UUID,
        addressee_id: UUID,
        status: String,
        created_at: Date?
    ) {
        self.id = id
        self.requester_id = requester_id
        self.addressee_id = addressee_id
        self.status = status
        self.created_at = created_at
    }
}

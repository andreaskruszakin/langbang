import Foundation

/// Raw unlock request row returned from the database (before enrichment with profile/habit data).
public struct UnlockRequestRow: Sendable {
    public let id: UUID
    public let requesterId: UUID
    public let approverId: UUID
    public let timeRequestedMinutes: Int
    public let pleaMessage: String
    public let responseMessage: String?
    public let status: String
    public let createdAt: Date

    public init(id: UUID, requesterId: UUID, approverId: UUID, timeRequestedMinutes: Int, pleaMessage: String, responseMessage: String?, status: String, createdAt: Date) {
        self.id = id
        self.requesterId = requesterId
        self.approverId = approverId
        self.timeRequestedMinutes = timeRequestedMinutes
        self.pleaMessage = pleaMessage
        self.responseMessage = responseMessage
        self.status = status
        self.createdAt = createdAt
    }
}

public protocol UnlockRequestRepositoryProtocol: Sendable {
    func fetchIncomingRequests(approverId: UUID) async throws -> [UnlockRequestRow]
    func fetchOutgoingRequests(requesterId: UUID) async throws -> [UnlockRequestRow]
    func createUnlockRequest(requesterId: UUID, approverId: UUID, timeMinutes: Int, plea: String) async throws -> UnlockRequestRow
    func respondToRequest(id: UUID, status: String, responseMessage: String?) async throws
}

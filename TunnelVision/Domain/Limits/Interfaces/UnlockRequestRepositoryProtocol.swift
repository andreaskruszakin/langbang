import Foundation

/// Raw unlock request row returned from the database (before enrichment with profile/habit data).
public struct UnlockRequestRow: Sendable {
    public let id: UUID
    public let requesterId: UUID
    public let approverId: UUID
    public let requestedApplicationToken: String?
    public let requestedCategoryToken: String?
    public let timeRequestedMinutes: Int
    public let pleaMessage: String
    public let responseMessage: String?
    public let status: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: UUID,
        requesterId: UUID,
        approverId: UUID,
        requestedApplicationToken: String? = nil,
        requestedCategoryToken: String? = nil,
        timeRequestedMinutes: Int,
        pleaMessage: String,
        responseMessage: String?,
        status: String,
        createdAt: Date,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.requesterId = requesterId
        self.approverId = approverId
        self.requestedApplicationToken = requestedApplicationToken
        self.requestedCategoryToken = requestedCategoryToken
        self.timeRequestedMinutes = timeRequestedMinutes
        self.pleaMessage = pleaMessage
        self.responseMessage = responseMessage
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}

public struct UnlockRequestNotificationDelivery: Sendable, Equatable {
    public let delivered: Bool
    public let message: String?

    public init(delivered: Bool, message: String? = nil) {
        self.delivered = delivered
        self.message = message
    }
}

public protocol UnlockRequestRepositoryProtocol: Sendable {
    func fetchIncomingRequests(approverId: UUID) async throws -> [UnlockRequestRow]
    func fetchOutgoingRequests(requesterId: UUID) async throws -> [UnlockRequestRow]
    func createUnlockRequest(
        requesterId: UUID,
        approverId: UUID,
        requestedApplicationToken: String?,
        requestedCategoryToken: String?,
        timeMinutes: Int,
        plea: String
    ) async throws -> UnlockRequestRow
    func deleteRequest(id: UUID) async throws
    func respondToRequest(id: UUID, status: String, responseMessage: String?) async throws
    func sendNotification(requestId: UUID) async throws -> UnlockRequestNotificationDelivery
}

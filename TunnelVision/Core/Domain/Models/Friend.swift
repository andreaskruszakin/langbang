//
//  Friend.swift
//  TunnelVision
//
//  Domain model representing a friendship connection.
//  Maps from PublicSchema.FriendsSelect via FriendMapper.
//

import Foundation

public struct Friend: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let requesterId: UUID
    public let addresseeId: UUID
    public let status: FriendStatus
    public let createdAt: Date

    public init(id: UUID, requesterId: UUID, addresseeId: UUID, status: FriendStatus, createdAt: Date) {
        self.id = id
        self.requesterId = requesterId
        self.addresseeId = addresseeId
        self.status = status
        self.createdAt = createdAt
    }

    /// The other user's ID from the current user's perspective
    public func otherUserId(currentUserId: UUID) -> UUID {
        currentUserId == requesterId ? addresseeId : requesterId
    }

    /// Whether this is an incoming request (current user is addressee)
    public func isIncomingRequest(currentUserId: UUID) -> Bool {
        currentUserId == addresseeId && status == .pending
    }

    /// Whether this is an outgoing request (current user is requester)
    public func isOutgoingRequest(currentUserId: UUID) -> Bool {
        currentUserId == requesterId && status == .pending
    }
}

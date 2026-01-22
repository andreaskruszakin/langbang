//
//  Friend.swift
//  TunnelVision
//
//  Domain model representing a friendship connection.
//  Maps from PublicSchema.FriendsSelect via FriendMapper.
//

import Foundation

struct Friend: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let requesterId: UUID
    let addresseeId: UUID
    let status: FriendStatus
    let createdAt: Date

    /// The other user's ID from the current user's perspective
    func otherUserId(currentUserId: UUID) -> UUID {
        currentUserId == requesterId ? addresseeId : requesterId
    }

    /// Whether this is an incoming request (current user is addressee)
    func isIncomingRequest(currentUserId: UUID) -> Bool {
        currentUserId == addresseeId && status == .pending
    }

    /// Whether this is an outgoing request (current user is requester)
    func isOutgoingRequest(currentUserId: UUID) -> Bool {
        currentUserId == requesterId && status == .pending
    }
}

// MARK: - FriendStatus (reused from PublicSchema)

typealias FriendStatus = PublicSchema.FriendStatus

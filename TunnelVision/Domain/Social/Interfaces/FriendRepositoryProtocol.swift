//
//  FriendRepositoryProtocol.swift
//  TunnelVision
//
//  Domain interface defining friend/social data operations.
//  Implemented by RemoteFriendRepository in the Data layer.
//

import Foundation

public protocol FriendRepositoryProtocol: Sendable {
    // MARK: - Fetch
    func fetchFriends(userId: UUID) async throws -> [Friend]
    func fetchPendingRequests(userId: UUID) async throws -> [Friend]
    func fetchFriendship(userId: UUID, otherUserId: UUID) async throws -> Friend?

    // MARK: - Mutate
    func createFriendship(from requesterId: UUID, to addresseeId: UUID, status: FriendStatus) async throws -> Friend
    func sendFriendRequest(from requesterId: UUID, to addresseeId: UUID, referralCodeUsed: String?) async throws -> Friend
    func acceptFriendRequest(friendId: UUID) async throws -> Friend
    func declineFriendRequest(friendId: UUID) async throws
    func removeFriend(friendId: UUID) async throws
    func blockUser(friendId: UUID) async throws
}

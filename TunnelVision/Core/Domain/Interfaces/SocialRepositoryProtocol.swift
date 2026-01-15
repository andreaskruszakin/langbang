import Foundation

public protocol SocialRepositoryProtocol {

    // MARK: - Friends
    func fetchAcceptedFriends(userId: UUID) async throws -> [FriendshipRow]
    func fetchFriendship(userId1: UUID, userId2: UUID) async throws -> DBFriend?
    func deleteFriendship(id: UUID) async throws
    func insertFriendRequest(requesterId: UUID, addresseeId: UUID, status: String) async throws
    func updateFriendshipStatus(id: UUID, status: String) async throws
    func updateFriendship(id: UUID, status: String, requesterId: UUID, addresseeId: UUID) async throws
    func fetchPendingFriendRequests(userId: UUID) async throws -> [FriendRow]
}

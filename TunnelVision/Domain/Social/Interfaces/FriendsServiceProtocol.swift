import Foundation

public protocol FriendsServiceProtocol: Sendable {
    func searchUsers(query: String) async throws -> [UserSearchResult]
    func sendFriendRequest(to addresseeId: UUID) async throws
    func sendFriendRequest(referralCode: String) async throws
    func accept(requestId: UUID) async throws
    func decline(requestId: UUID) async throws
    func remove(friendUserId: UUID) async throws
    func blockUser(_ blockedUserId: UUID) async throws
    func reportUser(_ reportedUserId: UUID, reason: String, details: String?) async throws
    func getFriendshipStatus(with userId: UUID) async throws -> String?
    func fetchFriends() async throws -> [UserSearchResult]
    func fetchPendingRequestsWithDetails() async throws -> [(Friend, UserSearchResult)]
    func fetchPendingBuddyInvites() async throws -> [HabitBuddyInvite]
    func acceptBuddyInvite(inviteId: UUID) async throws
    func declineBuddyInvite(inviteId: UUID) async throws
}

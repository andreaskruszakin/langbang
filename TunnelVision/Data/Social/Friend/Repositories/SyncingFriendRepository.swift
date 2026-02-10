import Foundation

final class SyncingFriendRepository: FriendRepositoryProtocol {
    private let local: LocalFriendRepository
    private let remote: FriendRepositoryProtocol
    private let syncTracker: SyncTracker

    init(local: LocalFriendRepository, remote: FriendRepositoryProtocol, syncTracker: SyncTracker) {
        self.local = local
        self.remote = remote
        self.syncTracker = syncTracker
    }

    func fetchFriends(userId: UUID) async throws -> [Friend] {
        let cached = await local.fetchFriends(ownerId: userId)
        let syncKey = "friends_list_\(userId.uuidString.lowercased())"
        
        if !cached.isEmpty {
            if await syncTracker.startSync(key: syncKey) {
                Task {
                    do {
                        let fresh = try await remote.fetchFriends(userId: userId)
                        await local.upsertFriends(fresh, ownerId: userId)
                        await syncTracker.endSync(key: syncKey, success: true)
                    } catch {
                        await syncTracker.endSync(key: syncKey, success: false)
                    }
                }
            }
            return cached
        }
        
        let friends = try await remote.fetchFriends(userId: userId)
        await local.upsertFriends(friends, ownerId: userId)
        await syncTracker.endSync(key: syncKey, success: true)
        return friends
    }

    func fetchPendingRequests(userId: UUID) async throws -> [Friend] {
        try await remote.fetchPendingRequests(userId: userId)
    }

    func fetchFriendship(userId: UUID, otherUserId: UUID) async throws -> Friend? {
        try await remote.fetchFriendship(userId: userId, otherUserId: otherUserId)
    }

    func sendFriendRequest(from requesterId: UUID, to addresseeId: UUID, referralCodeUsed: String?) async throws -> Friend {
        let friend = try await remote.sendFriendRequest(from: requesterId, to: addresseeId, referralCodeUsed: referralCodeUsed)
        await local.upsertFriends([friend], ownerId: requesterId)
        return friend
    }

    func createFriendship(from requesterId: UUID, to addresseeId: UUID, status: FriendStatus) async throws -> Friend {
        let friend = try await remote.createFriendship(from: requesterId, to: addresseeId, status: status)
        await local.upsertFriends([friend], ownerId: requesterId)
        return friend
    }

    func acceptFriendRequest(friendId: UUID) async throws -> Friend {
        let friend = try await remote.acceptFriendRequest(friendId: friendId)
        // Note: ownerId resolution for updates is complex; usually we just sync full list later
        return friend
    }

    func declineFriendRequest(friendId: UUID) async throws {
        try await remote.declineFriendRequest(friendId: friendId)
        await local.deleteFriend(id: friendId)
    }

    func removeFriend(friendId: UUID) async throws {
        try await remote.removeFriend(friendId: friendId)
        await local.deleteFriend(id: friendId)
    }

    func blockUser(friendId: UUID) async throws {
        try await remote.blockUser(friendId: friendId)
    }
}

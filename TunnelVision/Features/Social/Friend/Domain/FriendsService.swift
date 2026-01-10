import Foundation
import Supabase

final class FriendsService {
    private let repository: RepositoryProtocol
    private let getCurrentUserId: () -> UUID?

    init(
        repository: RepositoryProtocol = SupabaseManager.shared.repository,
        getCurrentUserId: @escaping () -> UUID?
    ) {
        self.repository = repository
        self.getCurrentUserId = getCurrentUserId
    }

    func searchUsers(query: String) async throws -> [SupabaseManager.UserSearchResult] {
        let rows = try await repository.searchProfiles(query: query, limit: 20)
        var users = rows.map { $0.asUserSearchResult }
        if let currentId = getCurrentUserId()?.uuidString {
            users = users.filter { $0.id != currentId }
        }
        return users
    }

    func sendFriendRequest(to addresseeId: UUID) async throws {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        
        // delete old declined
        if let existing = try await repository.fetchFriendship(userId1: currentUserId, userId2: addresseeId),
           existing.status == "declined", let existingId = existing.id {
            try await repository.deleteFriendship(id: existingId)
        }
        
        try await repository.insertFriendRequest(
            requesterId: currentUserId,
            addresseeId: addresseeId,
            status: "pending"
        )
    }

    func accept(requestId: UUID) async throws {
        try await repository.updateFriendshipStatus(id: requestId, status: "accepted")
    }

    func decline(requestId: UUID) async throws {
        try await repository.updateFriendshipStatus(id: requestId, status: "declined")
    }

    func remove(friendUserId: UUID) async throws {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        if let existing = try await repository.fetchFriendship(userId1: currentUserId, userId2: friendUserId),
           let existingId = existing.id {
            try await repository.deleteFriendship(id: existingId)
        }
    }
    
    // MARK: - Block User
    
    /// Blocks a user. This updates any existing friendship to "blocked" status
    /// or creates a new blocked relationship.
    func blockUser(_ blockedUserId: UUID) async throws {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        
        if let existing = try await repository.fetchFriendship(userId1: currentUserId, userId2: blockedUserId),
           let existingId = existing.id {
            // Update existing relationship to blocked
            try await repository.updateFriendship(
                id: existingId,
                status: "blocked",
                requesterId: currentUserId,
                addresseeId: blockedUserId
            )
        } else {
            // Create new blocked relationship
            try await repository.insertFriendRequest(
                requesterId: currentUserId,
                addresseeId: blockedUserId,
                status: "blocked"
            )
        }
    }
    
    // MARK: - Report User
    
    /// Reports a user for abusive behavior
    func reportUser(_ reportedUserId: UUID, reason: String, details: String? = nil) async throws {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        try await repository.createReport(
            reporterId: currentUserId,
            reportedUserId: reportedUserId,
            reason: reason,
            details: details
        )
    }
    
    // MARK: - Check Friendship Status
    
    /// Returns the friendship status with a user (nil if no relationship)
    func getFriendshipStatus(with userId: UUID) async throws -> String? {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let friendship = try await repository.fetchFriendship(userId1: currentUserId, userId2: userId)
        return friendship?.status
    }

    func fetchFriends() async throws -> [SupabaseManager.UserSearchResult] {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let list = try await repository.fetchAcceptedFriends(userId: currentUserId)
        let friendIds: [UUID] = list.compactMap { fr in
            if fr.requester_id == currentUserId { return fr.addressee_id }
            if fr.addressee_id == currentUserId { return fr.requester_id }
            return nil
        }
        if friendIds.isEmpty { return [] }
        let rows = try await repository.fetchProfiles(ids: friendIds)
        var users = rows.map { $0.asUserSearchResult }
        for i in 0..<users.count { users[i].friendRequestStatus = .accepted }
        return users
    }

    func fetchPendingRequestsWithDetails() async throws -> [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let requests = try await repository.fetchPendingFriendRequests(userId: currentUserId)
        if requests.isEmpty { return [] }
        
        let requesterIds = requests.map { $0.requester_id }
        let rows = try await repository.fetchProfiles(ids: requesterIds)
        let users = rows.map { $0.asUserSearchResult }
        
        var result: [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] = []
        for request in requests {
            if let user = users.first(where: { $0.id.lowercased() == request.requester_id.uuidString.lowercased() }) {
                result.append((request.asFriendRequest, user))
            }
        }
        return result
    }
}

private extension UserProfileRow {
    var asUserSearchResult: SupabaseManager.UserSearchResult {
        let decoder = JSONDecoder()
        let data = try! JSONEncoder().encode(self)
        return try! JSONDecoder.tv().decode(SupabaseManager.UserSearchResult.self, from: data)
    }
}

private extension FriendRow {
    var asFriendRequest: SupabaseManager.FriendRequest {
        SupabaseManager.FriendRequest(
            id: id,
            requester_id: requester_id,
            addressee_id: addressee_id,
            status: status,
            created_at: created_at
        )
    }
}

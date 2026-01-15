import Foundation
import Supabase

@MainActor
final class FriendsService {
    private let socialRepository: SocialRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        socialRepository: SocialRepositoryProtocol? = nil,
        profileRepository: ProfileRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil
    ) {
        let supabase = SupabaseManager.shared
        
        if let socialRepository {
            self.socialRepository = socialRepository
        } else {
            self.socialRepository = supabase.repositoryRegistry.socialRepository
        }
        
        if let profileRepository {
            self.profileRepository = profileRepository
        } else {
            self.profileRepository = supabase.repositoryRegistry.profileRepository
        }
        
        if let sessionProvider {
            self.sessionProvider = sessionProvider
        } else {
            self.sessionProvider = supabase.authStore
        }
    }

    func searchUsers(query: String) async throws -> [SupabaseManager.UserSearchResult] {
        let rows = try await self.profileRepository.searchProfiles(query: query, limit: 20)
        var users = rows.map { $0.asUserSearchResult }
        if let currentId = sessionProvider.getCurrentSession()?.userId.uuidString {
            users = users.filter { $0.id != currentId }
        }
        return users
    }

    func sendFriendRequest(to addresseeId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        // delete old declined
        if let existing = try await self.socialRepository.fetchFriendship(userId1: currentUserId, userId2: addresseeId),
           existing.status.rawValue == "declined", let existingId = existing.id {
            try await self.socialRepository.deleteFriendship(id: existingId)
        }
        
        try await self.socialRepository.insertFriendRequest(
            requesterId: currentUserId,
            addresseeId: addresseeId,
            status: "pending"
        )
    }

    func accept(requestId: UUID) async throws {
        try await self.socialRepository.updateFriendshipStatus(id: requestId, status: "accepted")
    }

    func decline(requestId: UUID) async throws {
        try await self.socialRepository.updateFriendshipStatus(id: requestId, status: "declined")
    }

    func remove(friendUserId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        if let existing = try await self.socialRepository.fetchFriendship(userId1: currentUserId, userId2: friendUserId),
           let existingId = existing.id {
            try await self.socialRepository.deleteFriendship(id: existingId)
        }
    }
    
    // MARK: - Block User
    
    /// Blocks a user. This updates any existing friendship to "blocked" status
    /// or creates a new blocked relationship.
    func blockUser(_ blockedUserId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        if let existing = try await self.socialRepository.fetchFriendship(userId1: currentUserId, userId2: blockedUserId),
           let existingId = existing.id {
            // Update existing relationship to blocked
            try await self.socialRepository.updateFriendship(
                id: existingId,
                status: "blocked",
                requesterId: currentUserId,
                addresseeId: blockedUserId
            )
        } else {
            // Create new blocked relationship
            try await self.socialRepository.insertFriendRequest(
                requesterId: currentUserId,
                addresseeId: blockedUserId,
                status: "blocked"
            )
        }
    }
    
    // MARK: - Report User
    
    /// Reports a user for abusive behavior
    func reportUser(_ reportedUserId: UUID, reason: String, details: String? = nil) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        try await self.profileRepository.createReport(
            reporterId: currentUserId,
            reportedUserId: reportedUserId,
            reason: reason,
            details: details
        )
    }
    
    // MARK: - Check Friendship Status
    
    /// Returns the friendship status with a user (nil if no relationship)
    func getFriendshipStatus(with userId: UUID) async throws -> String? {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let friendship = try await self.socialRepository.fetchFriendship(userId1: currentUserId, userId2: userId)
        return friendship?.status.rawValue
    }

    func fetchFriends() async throws -> [SupabaseManager.UserSearchResult] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let list = try await self.socialRepository.fetchAcceptedFriends(userId: currentUserId)
        
        #if DEBUG
        print("👥 [FriendsService] fetchFriends: got \(list.count) friendship rows, currentUserId=\(currentUserId)")
        #endif
        
        let friendIds: [UUID] = list.compactMap { fr in
            if fr.requester_id == currentUserId { return fr.addressee_id }
            if fr.addressee_id == currentUserId { return fr.requester_id }
            return nil
        }
        
        #if DEBUG
        print("👥 [FriendsService] Extracted \(friendIds.count) friend IDs: \(friendIds.map { $0.uuidString })")
        #endif
        
        if friendIds.isEmpty { return [] }
        let rows = try await self.profileRepository.fetchProfilesExtended(ids: friendIds)
        var users = rows.map { $0.asUserSearchResult }
        for i in 0..<users.count { users[i].friendRequestStatus = .accepted }
        return users
    }

    func fetchPendingRequestsWithDetails() async throws -> [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let requests = try await self.socialRepository.fetchPendingFriendRequests(userId: currentUserId)
        if requests.isEmpty { return [] }
        
        let requesterIds = requests.map { $0.requester_id }
        let rows = try await self.profileRepository.fetchProfilesExtended(ids: requesterIds)
        let users = rows.map { $0.asUserSearchResult }
        
        var result: [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] = []
        for request in requests {
            if let user = users.first(where: { $0.id.lowercased() == request.requester_id.supabaseString }) {
                result.append((request.asFriendRequest, user))
            }
        }
        return result
    }

    

    
}

private extension UserProfileRow {
    var asUserSearchResult: SupabaseManager.UserSearchResult {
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

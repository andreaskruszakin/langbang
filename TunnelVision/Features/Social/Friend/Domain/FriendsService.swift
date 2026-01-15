import Foundation
import Supabase

@MainActor
final class FriendsService {
    private let friendRepository: FriendRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        friendRepository: FriendRepositoryProtocol? = nil,
        profileRepository: ProfileRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil
    ) {
        let supabase = SupabaseManager.shared
        
        if let friendRepository {
            self.friendRepository = friendRepository
        } else {
            self.friendRepository = supabase.repositoryRegistry.friendRepository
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
        let users = try await self.profileRepository.fetchProfiles(query: query, limit: 20)
        var results = users.map { $0.asUserSearchResult }
        if let currentId = sessionProvider.getCurrentSession()?.userId.uuidString.lowercased() {
            results = results.filter { $0.id.lowercased() != currentId }
        }
        return results
    }

    func sendFriendRequest(to addresseeId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        // If a friendship already exists (pending, accepted, or blocked), we don't send a new request
        // The repository sendFriendRequest will handle the insert
        
        _ = try await self.friendRepository.sendFriendRequest(
            from: currentUserId,
            to: addresseeId
        )
    }

    func accept(requestId: UUID) async throws {
        _ = try await self.friendRepository.acceptFriendRequest(friendId: requestId)
    }

    func decline(requestId: UUID) async throws {
        try await self.friendRepository.declineFriendRequest(friendId: requestId)
    }

    func remove(friendUserId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        if let existing = try await self.friendRepository.fetchFriendship(userId: currentUserId, otherUserId: friendUserId) {
            try await self.friendRepository.removeFriend(friendId: existing.id)
        }
    }
    
    // MARK: - Block User
    
    /// Blocks a user. This updates any existing friendship to "blocked" status
    /// or creates a new blocked relationship.
    func blockUser(_ blockedUserId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        if let existing = try await self.friendRepository.fetchFriendship(userId: currentUserId, otherUserId: blockedUserId) {
            // Update existing relationship to blocked
            try await self.friendRepository.blockUser(friendId: existing.id)
        } else {
            // Create new blocked relationship
            // For now, using sendFriendRequest and then updating to blocked if no direct createBlocked exists
            // Actually, let's see if we should add createFriendship with status
            let friend = try await self.friendRepository.sendFriendRequest(from: currentUserId, to: blockedUserId)
            try await self.friendRepository.blockUser(friendId: friend.id)
        }
    }
    
    // MARK: - Report User
    
    /// Reports a user for abusive behavior
    func reportUser(_ reportedUserId: UUID, reason: String, details: String? = nil) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let report = UserReport(
            reporterId: currentUserId,
            reportedUserId: reportedUserId,
            reason: reason,
            details: details
        )
        _ = try await self.profileRepository.createUserReport(report)
    }
    
    // MARK: - Check Friendship Status
    
    /// Returns the friendship status with a user (nil if no relationship)
    func getFriendshipStatus(with userId: UUID) async throws -> String? {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let friendship = try await self.friendRepository.fetchFriendship(userId: currentUserId, otherUserId: userId)
        return friendship?.status.rawValue
    }

    func fetchFriends() async throws -> [SupabaseManager.UserSearchResult] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let list = try await self.friendRepository.fetchFriends(userId: currentUserId)
        
        #if DEBUG
        print("👥 [FriendsService] fetchFriends: got \(list.count) friendship rows, currentUserId=\(currentUserId)")
        #endif
        
        let friendIds: [UUID] = list.compactMap { fr in
            if fr.requesterId == currentUserId { return fr.addresseeId }
            if fr.addresseeId == currentUserId { return fr.requesterId }
            return nil
        }
        
        #if DEBUG
        print("👥 [FriendsService] Extracted \(friendIds.count) friend IDs: \(friendIds.map { $0.uuidString })")
        #endif
        
        if friendIds.isEmpty { return [] }
        let users = try await self.profileRepository.fetchProfiles(ids: friendIds)
        var results = users.map { $0.asUserSearchResult }
        for i in 0..<results.count { results[i].friendRequestStatus = .accepted }
        return results
    }

    func fetchPendingRequestsWithDetails() async throws -> [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let requests = try await self.friendRepository.fetchPendingRequests(userId: currentUserId)
        if requests.isEmpty { return [] }
        
        let requesterIds = requests.map { $0.requesterId }
        let users = try await self.profileRepository.fetchProfiles(ids: requesterIds)
        let results = users.map { $0.asUserSearchResult }
        
        var finalResult: [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] = []
        for request in requests {
            if let user = results.first(where: { $0.id.lowercased() == request.requesterId.supabaseString }) {
                finalResult.append((request.asFriendRequest, user))
            }
        }
        return finalResult
    }

    

    
}

private extension AppUser {
    var asUserSearchResult: SupabaseManager.UserSearchResult {
        SupabaseManager.UserSearchResult(
            id: id.supabaseString,
            username: username,
            displayName: displayName,
            profile_image_url: profileImageUrl,
            isPremium: isPremium
        )
    }
}

private extension Friend {
    var asFriendRequest: SupabaseManager.FriendRequest {
        SupabaseManager.FriendRequest(
            id: id,
            requester_id: requesterId,
            addressee_id: addresseeId,
            status: status.rawValue,
            created_at: createdAt
        )
    }
}

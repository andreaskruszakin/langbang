import Foundation

final class FriendsService: FriendsServiceProtocol {
    private let friendRepository: FriendRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol
    private let referralService: ReferralServiceProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        friendRepository: FriendRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        habitRepository: HabitRepositoryProtocol,
        referralService: ReferralServiceProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.friendRepository = friendRepository
        self.profileRepository = profileRepository
        self.habitRepository = habitRepository
        self.referralService = referralService
        self.sessionProvider = sessionProvider
    }

    func searchUsers(query: String) async throws -> [UserSearchResult] {
        let users = try await self.profileRepository.fetchProfiles(query: query, limit: 20)
        var results = users.map { $0.asUserSearchResult }
        if let currentId = sessionProvider.getCurrentSession()?.userId.uuidString.lowercased() {
            results = results.filter { $0.id.lowercased() != currentId }
        }
        return results
    }

    func sendFriendRequest(to addresseeId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
        
        if let existing = try await friendRepository.fetchFriendship(userId: currentUserId, otherUserId: addresseeId) {
            switch existing.status {
            case .accepted:
                throw DomainError.backend("You're already friends.")
            case .blocked:
                throw DomainError.backend("You can't send a friend request to this user.")
            case .pending:
                if existing.isOutgoingRequest(currentUserId: currentUserId) {
                    throw DomainError.backend("Friend request already sent.")
                } else {
                    throw DomainError.backend("This user already sent you a request.")
                }
            }
        }
        
        _ = try await self.friendRepository.sendFriendRequest(
            from: currentUserId,
            to: addresseeId,
            referralCodeUsed: nil
        )
    }

    func sendFriendRequest(referralCode: String) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else {
            throw DomainError.notAuthenticated
        }

        let trimmedCode = referralCode.trimmed.uppercased()
        guard let addresseeId = try await referralService.lookupUserId(byReferralCode: trimmedCode) else {
            throw DomainError.backend("Referral code not found.")
        }

        if let existing = try await friendRepository.fetchFriendship(userId: currentUserId, otherUserId: addresseeId) {
            switch existing.status {
            case .accepted:
                throw DomainError.backend("You're already friends.")
            case .blocked:
                throw DomainError.backend("You can't send a friend request to this user.")
            case .pending:
                if existing.isOutgoingRequest(currentUserId: currentUserId) {
                    throw DomainError.backend("Friend request already sent.")
                } else {
                    throw DomainError.backend("This user already sent you a request.")
                }
            }
        }

        _ = try await friendRepository.sendFriendRequest(
            from: currentUserId,
            to: addresseeId,
            referralCodeUsed: trimmedCode
        )
    }

    func accept(requestId: UUID) async throws {
        _ = try await self.friendRepository.acceptFriendRequest(friendId: requestId)
    }

    func decline(requestId: UUID) async throws {
        try await self.friendRepository.declineFriendRequest(friendId: requestId)
    }

    func remove(friendUserId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
        if let existing = try await self.friendRepository.fetchFriendship(userId: currentUserId, otherUserId: friendUserId) {
            try await self.friendRepository.removeFriend(friendId: existing.id)
        }
    }
    
    // MARK: - Block User
    
    /// Blocks a user. This updates any existing friendship to "blocked" status
    /// or creates a new blocked relationship.
    func blockUser(_ blockedUserId: UUID) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
        
        if let existing = try await self.friendRepository.fetchFriendship(userId: currentUserId, otherUserId: blockedUserId) {
            // Update existing relationship to blocked
            try await self.friendRepository.blockUser(friendId: existing.id)
        } else {
            // Create new blocked relationship without sending a pending request
            _ = try await self.friendRepository.createFriendship(from: currentUserId, to: blockedUserId, status: .blocked)
        }
    }
    
    // MARK: - Report User
    
    /// Reports a user for abusive behavior
    func reportUser(_ reportedUserId: UUID, reason: String, details: String? = nil) async throws {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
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
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
        let friendship = try await self.friendRepository.fetchFriendship(userId: currentUserId, otherUserId: userId)
        return friendship?.status.rawValue
    }

    func fetchFriends() async throws -> [UserSearchResult] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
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

    func fetchPendingRequestsWithDetails() async throws -> [(Friend, UserSearchResult)] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
        let requests = try await self.friendRepository.fetchPendingRequests(userId: currentUserId)
        if requests.isEmpty { return [] }
        
        let requesterIds = requests.map { $0.requesterId }
        let users = try await self.profileRepository.fetchProfiles(ids: requesterIds)
        let results = users.map { $0.asUserSearchResult }
        
        var finalResult: [(Friend, UserSearchResult)] = []
        for request in requests {
            if let user = results.first(where: { $0.id.lowercased() == request.requesterId.uuidString.lowercased() }) {
                finalResult.append((request, user))
            }
        }
        return finalResult
    }

    func fetchPendingBuddyInvites() async throws -> [HabitBuddyInvite] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw DomainError.notAuthenticated }
        return try await habitRepository.fetchIncomingHabitBuddyInvites(userId: currentUserId)
    }

    func acceptBuddyInvite(inviteId: UUID) async throws {
        try await habitRepository.acceptHabitBuddyInvite(inviteId: inviteId)
    }

    func declineBuddyInvite(inviteId: UUID) async throws {
        try await habitRepository.declineHabitBuddyInvite(inviteId: inviteId)
    }
}

private extension AppUser {
    var asUserSearchResult: UserSearchResult {
        UserSearchResult(
            id: id.uuidString.lowercased(),
            username: username,
            displayName: displayName,
            profileImageUrl: profileImageUrl,
            isPremium: isPremium
        )
    }
}

// Removed redundant Friend -> FriendRequest mapping extension

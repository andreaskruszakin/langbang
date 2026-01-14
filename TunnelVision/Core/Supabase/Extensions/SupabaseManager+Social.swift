import Foundation

/// Social features (friends) for SupabaseManager.
extension SupabaseManager {
    
    // MARK: - User Search
    
    /// Searches for users by username.
    func searchUsers(query: String, completion: @escaping ([UserSearchResult]?, String?) -> Void) {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion([], nil)
            return
        }
        
        #if DEBUG
        print("🔍 Searching users: '\(query)'")
        #endif
        
        Task { @MainActor in
            do {
                let users = try await friendsService.searchUsers(query: query)
                
                // Filter out current user
                if let currentUserId = currentUser?.id.description {
                    let filtered = users.filter { $0.id != currentUserId }
                    completion(filtered, nil)
                } else {
                    completion([], "Failed to filter out current user")
                }
            } catch {
                #if DEBUG
                print("❌ Search error: \(error.localizedDescription)")
                #endif
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Friend Requests
    
    /// Sends a friend request.
    func sendFriendRequest(to userId: String, completion: @escaping (Bool, String?) -> Void) {
        guard let addressee = UUID(uuidString: userId) else {
            completion(false, "Invalid user id")
            return
        }
        Task {
            do {
                try await friendsService.sendFriendRequest(to: addressee)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Accepts a friend request.
    func acceptFriendRequest(requestId: UUID, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do {
                try await friendsService.accept(requestId: requestId)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Declines a friend request.
    func declineFriendRequest(requestId: UUID, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do {
                try await friendsService.decline(requestId: requestId)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Friends List
    
    /// Fetches accepted friends.
    func fetchFriends(completion: @escaping ([UserSearchResult]?, String?) -> Void) {
        guard currentUser?.id != nil else {
            completion(nil, "User not authenticated")
            return
        }
        Task {
            do {
                let users = try await friendsService.fetchFriends()
                completion(users, nil)
            } catch {
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Removes a friend.
    func removeFriend(friendUserId: String, completion: @escaping (Bool, String?) -> Void) {
        guard let fid = UUID(uuidString: friendUserId) else {
            completion(false, "Invalid user id")
            return
        }
        Task {
            do {
                try await friendsService.remove(friendUserId: fid)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Fetches pending friend requests with user details.
    func fetchPendingFriendRequestsWithDetails(completion: @escaping ([(FriendRequest, UserSearchResult)]?, String?) -> Void) {
        guard currentUser?.id != nil else {
            completion(nil, "User not authenticated")
            return
        }
        Task {
            do {
                let pairs = try await friendsService.fetchPendingRequestsWithDetails()
                completion(pairs, nil)
            } catch {
                completion(nil, error.localizedDescription)
            }
        }
    }
}

import Foundation

/// Social features (friends, comments) for SupabaseManager.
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
    
    // MARK: - Today's Friends Posts
    
    /// Fetches today's posts for a vision (friends only + own).
    func fetchTodaysFriendsPosts(for visionId: UUID, completion: @escaping ([PostModel]?, String?) -> Void) {
        guard currentUser?.id != nil else {
            completion(nil, "User not authenticated")
            return
        }
        
        let calendar = Calendar.current
        let today = Date()
        let startOfDay = calendar.startOfDay(for: today)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        Task {
            do {
                let response = try await client.from("posts")
                    .select("id, user_id, vision_id, image_url_back, image_url_front, created_at")
                    .eq("vision_id", value: visionId.uuidString)
                    .gte("created_at", value: ISO8601DateFormatter().string(from: startOfDay))
                    .lt("created_at", value: ISO8601DateFormatter().string(from: endOfDay))
                    .order("created_at", ascending: false)
                    .execute()
                
                if response.status == 200 {
                    let posts = try JSONDecoder.tv().decode([PostModel].self, from: response.data)
                    completion(posts, nil)
                } else {
                    completion(nil, "Failed to fetch posts")
                }
            } catch {
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Comments
    
    /// Adds a comment to a post.
    func addComment(postId: UUID, commentText: String, visionCaptureId: UUID? = nil, completion: @escaping (Bool, String?) -> Void) {
        Task { @MainActor in
            do {
                _ = try await commentsService.addComment(postId: postId, text: commentText, visionCaptureId: visionCaptureId)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    /// Fetches comments for a post.
    func fetchCommentsForPost(postId: UUID, visionCaptureId: UUID? = nil, limit: Int = 20, completion: @escaping ([CommentModel]?, String?) -> Void) {
        Task { @MainActor in
            do {
                let comments = try await commentsService.fetchComments(postId: postId, visionCaptureId: visionCaptureId, limit: limit)
                completion(comments, nil)
            } catch {
                completion(nil, error.localizedDescription)
            }
        }
    }
    
    /// Gets comment count for a post.
    func fetchCommentCount(postId: UUID, visionCaptureId: UUID? = nil, completion: @escaping (Int, String?) -> Void) {
        Task { @MainActor in
            do {
                let count = try await commentsService.countComments(postId: postId, visionCaptureId: visionCaptureId)
                completion(count, nil)
            } catch {
                completion(0, error.localizedDescription)
            }
        }
    }
    
    /// Deletes a comment.
    func deleteComment(commentId: UUID, completion: @escaping (Bool, String?) -> Void) {
        guard let uid = currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        Task { @MainActor in
            do {
                try await commentsService.deleteComment(commentId: commentId, userId: uid)
                completion(true, nil)
            } catch {
                completion(false, error.localizedDescription)
            }
        }
    }
    
    // MARK: - Realtime: Comments
    
    /// Starts listening to comment changes for a post.
    func startCommentsStream(postId: UUID, visionCaptureId: UUID? = nil, onInsert: @escaping (CommentModel) -> Void) {
        commentsService.startCommentsStream(postId: postId, visionCaptureId: visionCaptureId, onInsert: onInsert)
    }
    
    /// Stops listening to comment changes.
    func stopCommentsStream() {
        commentsService.stopCommentsStream()
    }
}

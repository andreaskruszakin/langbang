import Foundation

public protocol SocialRepositoryProtocol {

    // MARK: - Comments
    func insertComment(postId: UUID, userId: UUID, text: String, visionCaptureId: UUID?) async throws -> CommentRow

    func fetchComments(postId: UUID, visionCaptureId: UUID?, beforeCreatedAtISO: String?, limit: Int) async throws -> [CommentWithProfileRow]

    func countComments(postId: UUID, visionCaptureId: UUID?) async throws -> Int

    func deleteComment(commentId: UUID, userId: UUID) async throws
    
    // MARK: - Posts
    func fetchPost(id: UUID) async throws -> PostRow
    
    func fetchPosts(userId: UUID, captureId: UUID) async throws -> [PostRow]

    func fetchPosts(visionId: UUID?, userId: UUID?, userIds: [UUID]?, startAt: Date?, endAt: Date?, limit: Int, offset: Int) async throws -> [PostRow]

    func insertPost(userId: UUID, visionId: UUID, backURL: String, frontURL: String?, expiresAt: String?, visionCaptureId: UUID?) async throws

    func deletePost(postId: UUID) async throws

    func updatePostCaptureId(postId: UUID, captureId: UUID) async throws

    func fetchVisionPostsLite(userId: UUID, startAt: Date, endAt: Date) async throws -> [VisionPostLiteRow]

    func getPostImageURL(path: String) throws -> URL

    func deletePostImage(path: String) async throws

    func uploadPostImage(path: String, data: Data, contentType: String, cacheControl: String) async throws

    // MARK: - Likes

    func createLike(postId: UUID, userId: UUID) async throws -> DBLike
    
    func deleteLike(postId: UUID, userId: UUID) async throws

    func checkLikeExists(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws -> Bool

    func insertLike(postId: UUID, userId: UUID, visionCaptureId: UUID?) async throws

    func deleteLike(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws

    func fetchLikeInfo(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws -> (count: Int, isLiked: Bool)

    func fetchLikes(postId: UUID, limit: Int) async throws -> [DBLike]

    func fetchLikesByCaptures(captureIds: [UUID]) async throws -> [CaptureLikeSummaryRow]

    func fetchLikesByPosts(postIds: [UUID]) async throws -> [PostLikeSummaryRow]

    // MARK: - Activity / Notifications
    func fetchRecentLikes(ownerId: UUID, since: Date) async throws -> [ActivityLikeRow]

    func fetchRecentComments(ownerId: UUID, since: Date) async throws -> [ActivityCommentRow]

    func fetchRecentBoosts(ownerId: UUID, since: Date) async throws -> [ActivityBoostRow]

    func fetchPostLikers(postId: UUID?, visionCaptureId: UUID?, limit: Int) async throws -> [UserProfileRow]

    // MARK: - Friends
    func fetchAcceptedFriends(userId: UUID) async throws -> [FriendshipRow]
    func fetchFriendship(userId1: UUID, userId2: UUID) async throws -> DBFriend?
    func deleteFriendship(id: UUID) async throws
    func insertFriendRequest(requesterId: UUID, addresseeId: UUID, status: String) async throws
    func updateFriendshipStatus(id: UUID, status: String) async throws
    func updateFriendship(id: UUID, status: String, requesterId: UUID, addresseeId: UUID) async throws

    func fetchPendingFriendRequests(userId: UUID) async throws -> [FriendRow]

    // MARK: - Boosts

    func tapBoost(visionId: UUID, targetUserId: UUID, boosterId: UUID) async throws

    func fetchBoosts(targetUserId: UUID, dayKey: String, habitIds: [UUID]) async throws -> [BoostRow]

    func fetchBoostsByUsers(userIds: [UUID], dayKey: String) async throws -> [BoostFullRow]

}

public struct CaptureLikeSummaryRow: Codable {
    public let vision_capture_id: UUID
    public let user_id: UUID
}

public struct PostLikeSummaryRow: Codable {
    public let post_id: UUID
    public let user_id: UUID
}
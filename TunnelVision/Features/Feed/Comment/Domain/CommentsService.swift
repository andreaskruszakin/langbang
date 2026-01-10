import Foundation
import Supabase
import UIKit
import Realtime

final class CommentsService {
    private let repository: RepositoryProtocol
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    private var commentsSubscription: RealtimeSubscription?
    private var commentsChannelKey: String?

    init(repository: RepositoryProtocol, client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.repository = repository
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    // Add a comment
    func addComment(postId: UUID, text: String, visionCaptureId: UUID? = nil) async throws -> SupabaseManager.CommentModel {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ServiceError.invalidPayload }

        let row = try await repository.insertComment(
            postId: postId,
            userId: userId,
            text: trimmed,
            visionCaptureId: visionCaptureId
        )

        return SupabaseManager.CommentModel(
            id: row.id,
            post_id: row.post_id,
            user_id: row.user_id,
            comment_text: row.comment_text,
            created_at: row.created_at
        )
    }

    // Fetch comments for a post (typed decode + embedded profile)
    func fetchComments(postId: UUID, visionCaptureId: UUID? = nil, limit: Int = 20) async throws -> [SupabaseManager.CommentModel] {
        try await fetchComments(postId: postId, visionCaptureId: visionCaptureId, beforeCreatedAtISO: nil, limit: limit)
    }

    /// Paged fetch supporting "before created_at" cursor. Newest → oldest ordering.
    func fetchComments(postId: UUID, visionCaptureId: UUID? = nil, beforeCreatedAtISO: String?, limit: Int = 50) async throws -> [SupabaseManager.CommentModel] {
        let results = try await repository.fetchComments(
            postId: postId,
            visionCaptureId: visionCaptureId,
            beforeCreatedAtISO: beforeCreatedAtISO,
            limit: limit
        )

        let models = results.map { row in
            var model = SupabaseManager.CommentModel(
                id: row.id,
                post_id: row.post_id,
                user_id: row.user_id,
                comment_text: row.comment_text,
                created_at: row.created_at
            )
            model.displayName = row.user_profiles?.displayName
            model.username = row.user_profiles?.username
            model.profileImageUrl = row.user_profiles?.profile_image_url
            return model
        }

        let sorted = models.sorted { ($0.created_at ?? .distantPast) > ($1.created_at ?? .distantPast) }
        let limited = Array(sorted.prefix(limit))

        #if DEBUG
        logPreview(limited)
        #endif

        await MainActor.run {
            limited.forEach { comment in
                AvatarStore.shared.upsert(
                    userId: comment.user_id.uuidString,
                    url: comment.profileImageUrl,
                    username: comment.username,
                    displayName: comment.displayName
                )
            }
        }
        return limited
    }

    // Count
    func countComments(postId: UUID, visionCaptureId: UUID? = nil) async throws -> Int {
        try await repository.countComments(postId: postId, visionCaptureId: visionCaptureId)
    }

    // Delete own comment
    func deleteComment(commentId: UUID, userId: UUID) async throws {
        try await repository.deleteComment(commentId: commentId, userId: userId)
    }

    // MARK: - Realtime (subscribe to new comments for a post)
    func startCommentsStream(postId: UUID, visionCaptureId: UUID? = nil, onInsert: @escaping (SupabaseManager.CommentModel) -> Void) {
        let filterClause: String
        if let captureId = visionCaptureId {
            filterClause = "vision_capture_id=eq.\(captureId.uuidString.lowercased())"
        } else {
            filterClause = "post_id=eq.\(postId.uuidString.lowercased())"
        }
        if commentsChannelKey == filterClause, commentsSubscription != nil {
            return
        }
        Task { [weak self] in
            guard let self else { return }
            await self.releaseCommentsSubscription(reason: "restart")
            let registry = SupabaseManager.shared.realtimeRegistry
            let key = RealtimeChannelKey(schema: "public", table: "comments", filter: filterClause)
            do {
                let subscription = try await registry.makeSubscription(key: key, source: "CommentsService") { channel in
                    channel.onPostgresChange(InsertAction.self, schema: "public", table: "comments", filter: filterClause) { action in
                        let rec = action.record
                        let iso = ISO8601DateFormatter()
                        guard let idStr = rec["id"]?.stringValue,
                              let postIdStr = rec["post_id"]?.stringValue,
                              let userIdStr = rec["user_id"]?.stringValue,
                              let text = rec["comment_text"]?.stringValue,
                              let cid = UUID(uuidString: idStr),
                              let pid2 = UUID(uuidString: postIdStr),
                              let uid = UUID(uuidString: userIdStr) else { return }
                        let createdAt = rec["created_at"]?.stringValue.flatMap { iso.date(from: $0) }
                        let model = SupabaseManager.CommentModel(
                            id: cid,
                            post_id: pid2,
                            user_id: uid,
                            comment_text: text,
                            created_at: createdAt
                        )
                        onInsert(model)
                    }
                }
                self.commentsSubscription = subscription
                self.commentsChannelKey = filterClause
            } catch {
                #if DEBUG
                print("❌ CommentsService startCommentsStream failed: \(error.localizedDescription)")
                #endif
            }
        }
    }

    func stopCommentsStream() {
        Task { [weak self] in
            await self?.releaseCommentsSubscription(reason: "stop")
        }
        commentsChannelKey = nil
    }

    private func releaseCommentsSubscription(reason: String) async {
        if let subscription = commentsSubscription {
            commentsSubscription = nil
            commentsChannelKey = nil
            await subscription.cancel(reason: reason)
        }
    }

#if DEBUG
    private func logPreview(_ comments: [SupabaseManager.CommentModel]) {
        print("📝 [CommentsService] returning \(comments.count) comments")
        comments.prefix(3).forEach { c in
            print("   • id=\(c.id?.uuidString ?? "nil") user=\(c.username ?? c.user_id.uuidString) created=\(c.created_at?.description ?? "nil") text=\(c.comment_text)")
        }
    }
#endif
}

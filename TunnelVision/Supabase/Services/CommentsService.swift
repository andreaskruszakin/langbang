import Foundation
import Supabase
import UIKit
import Realtime

final class CommentsService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    private var commentsSubscription: RealtimeSubscription?
    private var commentsChannelPostId: UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    // Add a comment
    func addComment(postId: UUID, text: String) async throws {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ServiceError.invalidPayload }

        let _ = try await client
            .from("comments")
            .insert([
                "post_id": postId.uuidString,
                "user_id": userId.uuidString.lowercased(),
                "comment_text": trimmed
            ])
            .execute()
    }

    // Fetch comments for a post (typed decode + embedded profile)
    func fetchComments(postId: UUID, limit: Int = 20) async throws -> [SupabaseManager.CommentModel] {
        struct CommentWithProfile: Decodable {
            let id: String
            let post_id: String
            let user_id: String
            let comment_text: String
            let created_at: String?
            let user_profiles: Profile?
            struct Profile: Decodable { let displayName: String?; let username: String?; let profile_image_url: String? }
        }

        let response = try await client
            .from("comments")
            .select("""
                id, post_id, user_id, comment_text, created_at,
                user_profiles!inner(displayName, username, profile_image_url)
            """)
            .eq("post_id", value: postId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()

        let decoder = JSONDecoder.tv()
        let arr = try decoder.decode([CommentWithProfile].self, from: response.data)
        let iso = ISO8601DateFormatter()
        let models: [SupabaseManager.CommentModel] = arr.compactMap { c in
            guard let cid = UUID(uuidString: c.id), let pid = UUID(uuidString: c.post_id), let uid = UUID(uuidString: c.user_id) else { return nil }
            var model = SupabaseManager.CommentModel(
                id: cid,
                post_id: pid,
                user_id: uid,
                comment_text: c.comment_text,
                created_at: c.created_at.flatMap { iso.date(from: $0) }
            )
            model.displayName = c.user_profiles?.displayName
            model.username = c.user_profiles?.username
            model.profileImageUrl = c.user_profiles?.profile_image_url
            return model
        }
        await MainActor.run {
            models.forEach { comment in
                AvatarStore.shared.upsert(
                    userId: comment.user_id.uuidString,
                    url: comment.profileImageUrl,
                    username: comment.username,
                    displayName: comment.displayName
                )
            }
        }
        return models
    }

    /// Paged fetch supporting "before created_at" cursor. Newest → oldest ordering.
    func fetchComments(postId: UUID, beforeCreatedAtISO: String?, limit: Int = 50) async throws -> [SupabaseManager.CommentModel] {
        struct CommentWithProfile: Decodable {
            let id: String
            let post_id: String
            let user_id: String
            let comment_text: String
            let created_at: String?
            let user_profiles: Profile?
            struct Profile: Decodable { let displayName: String?; let username: String?; let profile_image_url: String? }
        }

        var query = client
            .from("comments")
            .select("""
                id, post_id, user_id, comment_text, created_at,
                user_profiles!inner(displayName, username, profile_image_url)
            """)
            .eq("post_id", value: postId.uuidString)

        if let before = beforeCreatedAtISO { query = query.lt("created_at", value: before) }

        let response = try await query
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder.tv()
        let arr = try decoder.decode([CommentWithProfile].self, from: response.data)
        let iso = ISO8601DateFormatter()
        let models: [SupabaseManager.CommentModel] = arr.compactMap { c in
            guard let cid = UUID(uuidString: c.id), let pid = UUID(uuidString: c.post_id), let uid = UUID(uuidString: c.user_id) else { return nil }
            var model = SupabaseManager.CommentModel(
                id: cid,
                post_id: pid,
                user_id: uid,
                comment_text: c.comment_text,
                created_at: c.created_at.flatMap { iso.date(from: $0) }
            )
            model.displayName = c.user_profiles?.displayName
            model.username = c.user_profiles?.username
            model.profileImageUrl = c.user_profiles?.profile_image_url
            return model
        }
        await MainActor.run {
            models.forEach { comment in
                AvatarStore.shared.upsert(
                    userId: comment.user_id.uuidString,
                    url: comment.profileImageUrl,
                    username: comment.username,
                    displayName: comment.displayName
                )
            }
        }
        return models
    }

    // Count
    func countComments(postId: UUID) async throws -> Int {
        let response = try await client
            .from("comments")
            .select("id", head: true, count: .exact)
            .eq("post_id", value: postId.uuidString)
            .execute()
        return response.count ?? 0
    }

    // Delete own comment
    func deleteComment(commentId: UUID, userId: UUID) async throws {
        let _ = try await client
            .from("comments")
            .delete()
            .eq("id", value: commentId.uuidString)
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
    }

    // MARK: - Realtime (subscribe to new comments for a post)
    func startCommentsStream(postId: UUID, onInsert: @escaping (SupabaseManager.CommentModel) -> Void) {
        if commentsChannelPostId == postId, commentsSubscription != nil {
            return
        }
        Task { [weak self] in
            guard let self else { return }
            await self.releaseCommentsSubscription(reason: "restart")
            let registry = SupabaseManager.shared.realtimeRegistry
            let pid = postId.uuidString.lowercased()
            let key = RealtimeChannelKey(schema: "public", table: "comments", filter: "post_id=eq.\(pid)")
            do {
                let subscription = try await registry.makeSubscription(key: key, source: "CommentsService") { channel in
                    channel.onPostgresChange(InsertAction.self, schema: "public", table: "comments", filter: "post_id=eq.\(pid)") { action in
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
                self.commentsChannelPostId = postId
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
        commentsChannelPostId = nil
    }

    private func releaseCommentsSubscription(reason: String) async {
        if let subscription = commentsSubscription {
            commentsSubscription = nil
            commentsChannelPostId = nil
            await subscription.cancel(reason: reason)
        }
    }
}

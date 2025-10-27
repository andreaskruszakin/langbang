import Foundation
import Supabase
import UIKit
import Realtime

final class CommentsService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    private var commentsChannel: RealtimeChannelV2?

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
        return arr.compactMap { c in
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
        if let channel = commentsChannel { Task { await channel.unsubscribe() }; commentsChannel = nil }
        let pid = postId.uuidString.lowercased()
        let channel = client.realtimeV2.channel("comments-\(pid)")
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
        commentsChannel = channel
        Task { try? await channel.subscribeWithError() }
    }

    func stopCommentsStream() {
        if let channel = commentsChannel { Task { await channel.unsubscribe() }; commentsChannel = nil }
    }
}

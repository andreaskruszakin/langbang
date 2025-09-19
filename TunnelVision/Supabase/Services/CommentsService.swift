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
        guard !trimmed.isEmpty else { throw ServiceError.emptyComment }

        let _ = try await client
            .from("comments")
            .insert([
                "post_id": postId.uuidString,
                "user_id": userId.uuidString.lowercased(),
                "comment_text": trimmed
            ])
            .execute()
    }

    // Fetch comments for a post
    func fetchComments(postId: UUID, limit: Int = 20) async throws -> [SupabaseManager.CommentModel] {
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

        guard let jsonArray = try JSONSerialization.jsonObject(with: response.data) as? [[String: Any]] else {
            return []
        }

        var result: [SupabaseManager.CommentModel] = []
        let iso = ISO8601DateFormatter()
        for obj in jsonArray {
            if let id = obj["id"] as? String,
               let postIdStr = obj["post_id"] as? String,
               let userIdStr = obj["user_id"] as? String,
               let text = obj["comment_text"] as? String,
               let createdAtStr = obj["created_at"] as? String,
               let cid = UUID(uuidString: id),
               let pid = UUID(uuidString: postIdStr),
               let uid = UUID(uuidString: userIdStr) {
                var model = SupabaseManager.CommentModel(
                    id: cid,
                    post_id: pid,
                    user_id: uid,
                    comment_text: text,
                    created_at: iso.date(from: createdAtStr)
                )
                if let profile = obj["user_profiles"] as? [String: Any] {
                    model.displayName = profile["displayName"] as? String
                    model.username = profile["username"] as? String
                    model.profileImageUrl = profile["profile_image_url"] as? String
                }
                result.append(model)
            }
        }
        return result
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

enum ServiceError: Error {
    case notAuthenticated
    case emptyComment
}

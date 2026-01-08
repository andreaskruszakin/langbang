import Foundation
import Supabase

/// Standalone helpers for `likes` (complements PostsService like/unlike).
final class LikesService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    /// Creates a like by the current user for a post.
    func create(postId: UUID) async throws -> DBLike {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        struct Insert: Encodable { let post_id: String; let user_id: String }
        let payload = Insert(post_id: postId.uuidString, user_id: uid.uuidString)
        let res = try await client.from("likes").insert(payload).select().single().execute()
        return try JSONDecoder.tv().decode(DBLike.self, from: res.data)
    }

    /// Deletes the current user's like.
    func delete(postId: UUID) async throws {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        _ = try await client.from("likes").delete().eq("post_id", value: postId.uuidString).eq("user_id", value: uid.uuidString).execute()
    }

    /// Returns all likes for a post (limited).
    func list(postId: UUID, limit: Int = 100) async throws -> [DBLike] {
        let res = try await client.from("likes")
            .select("id,post_id,user_id,created_at")
            .eq("post_id", value: postId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        return try JSONDecoder.tv().decode([DBLike].self, from: res.data)
    }
}



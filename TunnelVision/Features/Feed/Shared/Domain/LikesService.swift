import Foundation
import Supabase

/// Standalone helpers for `likes` (complements PostsService like/unlike).
final class LikesService {
    private let client: SupabaseClient
    private let repository: RepositoryProtocol
    private let getCurrentUserId: () -> UUID?

    init(
        client: SupabaseClient,
        repository: RepositoryProtocol,
        getCurrentUserId: @escaping () -> UUID?
    ) {
        self.client = client
        self.repository = repository
        self.getCurrentUserId = getCurrentUserId
    }

    /// Creates a like by the current user for a post.
    func create(postId: UUID) async throws -> DBLike {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        return try await repository.createLike(postId: postId, userId: uid)
    }

    /// Deletes the current user's like.
    func delete(postId: UUID) async throws {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        try await repository.deleteLike(postId: postId, userId: uid)
    }

    /// Returns all likes for a post (limited).
    func list(postId: UUID, limit: Int = 100) async throws -> [DBLike] {
        try await repository.fetchLikes(postId: postId, limit: limit)
    }
}



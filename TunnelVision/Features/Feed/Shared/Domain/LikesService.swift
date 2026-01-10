import Foundation
import Supabase

/// Standalone helpers for `likes` (complements PostsService like/unlike).
final class LikesService {
    private let socialRepository: SocialRepositoryProtocol
    private let getCurrentUserId: () -> UUID?

    init(
        socialRepository: SocialRepositoryProtocol,
        getCurrentUserId: @escaping () -> UUID?
    ) {
        self.socialRepository = socialRepository
        self.getCurrentUserId = getCurrentUserId
    }

    /// Creates a like by the current user for a post.
    func create(postId: UUID) async throws -> DBLike {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        return try await self.socialRepository.createLike(postId: postId, userId: uid)
    }

    /// Deletes the current user's like.
    func delete(postId: UUID) async throws {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        try await self.socialRepository.deleteLike(postId: postId, userId: uid)
    }

    /// Returns all likes for a post (limited).
    func list(postId: UUID, limit: Int = 100) async throws -> [DBLike] {
        try await self.socialRepository.fetchLikes(postId: postId, limit: limit)
    }
}



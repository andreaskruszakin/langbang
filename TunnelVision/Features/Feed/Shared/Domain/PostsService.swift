import Foundation
import Supabase
import UIKit
import Realtime

final class PostsService {
    private let socialRepository: SocialRepositoryProtocol
    private let getCurrentUser: () -> (id: UUID, profileId: UUID)?
    private let storageService: PostStorageService
    private let likesRealtimeService: LikesRealtimeService
    private var likesSubscription: RealtimeSubscription?
    private var likesChannelPostId: UUID?

    init(
        socialRepository: SocialRepositoryProtocol,
        realtimeRegistry: RealtimeRegistry,
        getCurrentUser: @escaping () -> (id: UUID, profileId: UUID)?,
        visionCaptureService: VisionCaptureService? = nil
    ) {
        self.socialRepository = socialRepository
        self.getCurrentUser = getCurrentUser
        self.storageService = PostStorageService(socialRepository: socialRepository)
        self.likesRealtimeService = LikesRealtimeService(registry: realtimeRegistry)
    }

    func likePost(postId: UUID, visionCaptureId: UUID? = nil) async throws {
        guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }

        // Enforce uniqueness at the capture level when possible, falling back to post-based checks.
        let exists = try await self.socialRepository.checkLikeExists(
            postId: postId,
            visionCaptureId: visionCaptureId,
            userId: user.id
        )
        if exists { return }

        try await self.socialRepository.insertLike(
            postId: postId,
            userId: user.id,
            visionCaptureId: visionCaptureId
        )
    }
    
    func unlikePost(postId: UUID, visionCaptureId: UUID? = nil) async throws {
        guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }
        try await self.socialRepository.deleteLike(
            postId: postId,
            visionCaptureId: visionCaptureId,
            userId: user.id
        )
    }
    
    func fetchLikeInfo(postId: UUID, userId: UUID, visionCaptureId: UUID? = nil) async throws -> SupabaseManager.PostLikeInfo {
        let res = try await self.socialRepository.fetchLikeInfo(
            postId: postId,
            visionCaptureId: visionCaptureId,
            userId: userId
        )
        return SupabaseManager.PostLikeInfo(
            likeCount: res.count,
            isLikedByCurrentUser: res.isLiked
        )
    }

    // MARK: - Create Post
    // func createPost(
    //     backImageData: Data,
    //     frontImageData: Data?,
    //     visionId: UUID,
    //     visionCaptureId: UUID?
    // ) async throws {
    //     guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }
    //     let postId = UUID().uuidString.lowercased()
    //     let uploaded = try await storageService.uploadImages(
    //         backImageData: backImageData,
    //         frontImageData: frontImageData,
    //         userId: user.id,
    //         postId: postId
    //     )

    //     let expiry = Date(timeIntervalSinceNow: 30 * 24 * 60 * 60)
    //     let iso = ISO8601DateFormatter().string(from: expiry)

    //     try await self.socialRepository.insertPost(
    //         userId: user.id,
    //         visionId: visionId,
    //         backURL: uploaded.backURL.absoluteString,
    //         frontURL: uploaded.frontURL?.absoluteString,
    //         expiresAt: iso,
    //         visionCaptureId: visionCaptureId
    //     )
    // }

    // MARK: - Lists
    // func fetchFriendsPosts(limit: Int = 50, offset: Int = 0) async throws -> [SupabaseManager.PostModel] {
    //     let rows = try await self.socialRepository.fetchPosts(
    //         visionId: nil,
    //         userId: nil,
    //         userIds: nil,
    //         startAt: nil,
    //         endAt: nil,
    //         limit: limit,
    //         offset: offset
    //     )
    //     return rows.map { row in
    //         SupabaseManager.PostModel(
    //             id: row.id,
    //             user_id: row.user_id,
    //             vision_id: row.vision_id,
    //             image_url_back: row.image_url_back,
    //             image_url_front: row.image_url_front,
    //             created_at: row.created_at,
    //             vision_capture_id: row.vision_capture_id
    //         )
    //     }
    // }

    // func fetchAllPosts(limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
    //     let rows = try await self.socialRepository.fetchPosts(
    //         visionId: nil,
    //         userId: nil,
    //         userIds: nil,
    //         startAt: nil,
    //         endAt: nil,
    //         limit: limit,
    //         offset: 0
    //     )
    //     return rows.map { row in
    //         SupabaseManager.PostModel(
    //             id: row.id,
    //             user_id: row.user_id,
    //             vision_id: row.vision_id,
    //             image_url_back: row.image_url_back,
    //             image_url_front: row.image_url_front,
    //             created_at: row.created_at,
    //             vision_capture_id: row.vision_capture_id
    //         )
    //     }
    // }

    // func fetchTodaysPosts(for visionId: UUID, userId: UUID, limit: Int = 50, offset: Int = 0) async throws -> [SupabaseManager.PostModel] {
    //     let calendar = Calendar.current
    //     let startOfDay = calendar.startOfDay(for: Date())
    //     let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
    //     let rows = try await self.socialRepository.fetchPosts(
    //         visionId: visionId,
    //         userId: userId,
    //         userIds: nil,
    //         startAt: startOfDay,
    //         endAt: endOfDay,
    //         limit: limit,
    //         offset: offset
    //     )
    //     return rows.map { row in
    //         SupabaseManager.PostModel(
    //             id: row.id,
    //             user_id: row.user_id,
    //             vision_id: row.vision_id,
    //             image_url_back: row.image_url_back,
    //             image_url_front: row.image_url_front,
    //             created_at: row.created_at,
    //             vision_capture_id: row.vision_capture_id
    //         )
    //     }
    // }

    // Fetch today's posts for a habit limited to a set of users (e.g., current user + friends)
    // func fetchTodaysPostsForUsers(visionId: UUID, userIds: [UUID], limit: Int = 50, offset: Int = 0) async throws -> [SupabaseManager.PostModel] {
    //     guard !userIds.isEmpty else { return [] }
    //     let calendar = Calendar.current
    //     let startOfDay = calendar.startOfDay(for: Date())
    //     let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
    //     let rows = try await self.socialRepository.fetchPosts(
    //         visionId: visionId,
    //         userId: nil,
    //         userIds: userIds,
    //         startAt: startOfDay,
    //         endAt: endOfDay,
    //         limit: limit,
    //         offset: offset
    //     )
    //     return rows.map { row in
    //         SupabaseManager.PostModel(
    //             id: row.id,
    //             user_id: row.user_id,
    //             vision_id: row.vision_id,
    //             image_url_back: row.image_url_back,
    //             image_url_front: row.image_url_front,
    //             created_at: row.created_at,
    //             vision_capture_id: row.vision_capture_id
    //         )
    //     }
    // }

    func fetchUserPosts(userId: UUID, limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let rows = try await self.socialRepository.fetchPosts(
            visionId: nil,
            userId: userId,
            userIds: nil,
            startAt: nil,
            endAt: nil,
            limit: limit,
            offset: 0
        )
        return rows.map { row in
            SupabaseManager.PostModel(
                id: row.id,
                user_id: row.user_id,
                vision_id: row.vision_id,
                image_url_back: row.image_url_back,
                image_url_front: row.image_url_front,
                created_at: row.created_at,
                vision_capture_id: row.vision_capture_id
            )
        }
    }

    func fetchMostRecentPost(visionId: UUID, userId: UUID) async throws -> SupabaseManager.PostModel? {
        let rows = try await self.socialRepository.fetchPosts(
            visionId: visionId,
            userId: userId,
            userIds: nil,
            startAt: nil,
            endAt: nil,
            limit: 1,
            offset: 0
        )
        return rows.first.flatMap { row in
            SupabaseManager.PostModel(
                id: row.id,
                user_id: row.user_id,
                vision_id: row.vision_id,
                image_url_back: row.image_url_back,
                image_url_front: row.image_url_front,
                created_at: row.created_at,
                vision_capture_id: row.vision_capture_id
            )
        }
    }

    func fetchVisionPosts(visionId: UUID, userId: UUID, limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let rows = try await self.socialRepository.fetchPosts(
            visionId: visionId,
            userId: userId,
            userIds: nil,
            startAt: nil,
            endAt: nil,
            limit: limit,
            offset: 0
        )
        return rows.map { row in
            SupabaseManager.PostModel(
                id: row.id,
                user_id: row.user_id,
                vision_id: row.vision_id,
                image_url_back: row.image_url_back,
                image_url_front: row.image_url_front,
                created_at: row.created_at,
                vision_capture_id: row.vision_capture_id
            )
        }
    }

    // MARK: - Realtime Likes
    func startLikesStream(postId: UUID, onChange: @escaping () -> Void) {
        if likesChannelPostId == postId, likesSubscription != nil {
            return
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                await self.releaseLikesSubscription(reason: "restart")
                let subscription = try await self.likesRealtimeService.makeSubscription(postId: postId, source: "PostsService", onChange: onChange)
                self.likesSubscription = subscription
                self.likesChannelPostId = postId
            } catch {
                #if DEBUG
                print("❌ PostsService startLikesStream failed: \(error.localizedDescription)")
                #endif
            }
        }
    }

    func stopLikesStream() {
        Task { [weak self] in
            await self?.releaseLikesSubscription(reason: "stop")
        }
        likesChannelPostId = nil
    }

    private func releaseLikesSubscription(reason: String) async {
        if let subscription = likesSubscription {
            likesSubscription = nil
            likesChannelPostId = nil
            await subscription.cancel(reason: reason)
        }
    }

    // MARK: - Likers list
    func fetchPostLikers(postId: UUID, visionCaptureId: UUID? = nil, limit: Int = 30) async throws -> [SupabaseManager.UserSearchResult] {
        let rows = try await self.socialRepository.fetchPostLikers(
            postId: postId,
            visionCaptureId: visionCaptureId,
            limit: limit
        )

        let users = rows.map { row in
            SupabaseManager.UserSearchResult(
                id: row.id.uuidString,
                username: row.username,
                displayName: row.displayName,
                profile_image_url: row.profile_image_url,
                isPremium: row.is_premium ?? false
            )
        }

        await MainActor.run {
            users.forEach { user in
                AvatarStore.shared.upsert(
                    userId: user.id,
                    url: user.profile_image_url,
                    username: user.username,
                    displayName: user.displayName
                )
            }
        }
        return users
    }

    // MARK: - Delete Post (row + storage images)
    func deletePost(post: SupabaseManager.PostModel) async throws {
        guard let _ = getCurrentUser() else { throw ServiceError.notAuthenticated }
        guard let postId = post.id else { throw NSError(domain: "PostsService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Missing post id"]) }

        try await self.socialRepository.deletePost(postId: postId)

        var pathsToRemove: [String] = []
        if let path = extractStoragePath(from: post.image_url_back, bucket: "posts") { pathsToRemove.append(path) }
        if let front = post.image_url_front, let path = extractStoragePath(from: front, bucket: "posts") { pathsToRemove.append(path) }
        
        for path in pathsToRemove {
            _ = try? await self.socialRepository.deletePostImage(path: path)
        }
    }

    private func extractStoragePath(from publicURL: String, bucket: String) -> String? {
        guard let range = publicURL.range(of: "/storage/v1/object/public/\(bucket)/") else { return nil }
        let path = String(publicURL[range.upperBound...])
        return path.isEmpty ? nil : path
    }

}

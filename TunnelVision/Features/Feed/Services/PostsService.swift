import Foundation
import Supabase
import UIKit
import Realtime

final class PostsService {
    private let client: SupabaseClient
    private let getCurrentUser: () -> (id: UUID, profileId: UUID)?
    private let storageService: PostStorageService
    private let likesRealtimeService: LikesRealtimeService
    private let visionCaptureService: VisionCaptureService?
    private var likesSubscription: RealtimeSubscription?
    private var likesChannelPostId: UUID?

    init(
        client: SupabaseClient,
        realtimeRegistry: RealtimeRegistry,
        getCurrentUser: @escaping () -> (id: UUID, profileId: UUID)?,
        visionCaptureService: VisionCaptureService? = nil
    ) {
        self.client = client
        self.getCurrentUser = getCurrentUser
        self.storageService = PostStorageService(client: client)
        self.likesRealtimeService = LikesRealtimeService(registry: realtimeRegistry)
        self.visionCaptureService = visionCaptureService
    }

    func likePost(postId: UUID, visionCaptureId: UUID? = nil) async throws {
        guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }

        // Enforce uniqueness at the capture level when possible, falling back to post-based checks.
        if let captureId = visionCaptureId {
            let existing = try await client.from("likes")
                .select("id", head: true, count: .exact)
                .eq("vision_capture_id", value: captureId.uuidString)
                .eq("user_id", value: user.id.uuidString)
                .execute()
            if (existing.count ?? 0) > 0 { return }
        } else {
            let existing = try await client.from("likes")
                .select("id", head: true, count: .exact)
                .eq("post_id", value: postId.uuidString)
                .eq("user_id", value: user.id.uuidString)
                .execute()
            if (existing.count ?? 0) > 0 { return }
        }

        struct LikePayload: Encodable {
            let post_id: String
            let user_id: String
            let vision_capture_id: String?
        }
        let payload = LikePayload(
            post_id: postId.uuidString,
            user_id: user.id.uuidString,
            vision_capture_id: visionCaptureId?.uuidString
        )
        _ = try await client.from("likes").insert(payload).execute()
    }
    
    func unlikePost(postId: UUID, visionCaptureId: UUID? = nil) async throws {
        guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }
        var query = client.from("likes").delete()
            .eq("user_id", value: user.id.uuidString)
        
        if let captureId = visionCaptureId {
            query = query.eq("vision_capture_id", value: captureId.uuidString)
        } else {
            query = query.eq("post_id", value: postId.uuidString)
        }
        
        _ = try await query.execute()
    }
    
    func fetchLikeInfo(postId: UUID, userId: UUID, visionCaptureId: UUID? = nil) async throws -> SupabaseManager.PostLikeInfo {
        if let captureId = visionCaptureId {
            let countRes = try await client.from("likes")
                .select("id", head: true, count: .exact)
                .eq("vision_capture_id", value: captureId.uuidString)
                .execute()
            let userRes = try await client.from("likes")
                .select("id")
                .eq("vision_capture_id", value: captureId.uuidString)
                .eq("user_id", value: userId.uuidString)
                .limit(1)
                .execute()
            return SupabaseManager.PostLikeInfo(
                likeCount: countRes.count ?? 0,
                isLikedByCurrentUser: !userRes.data.isEmpty
            )
        } else {
            let countRes = try await client.from("likes")
                .select("id", head: true, count: .exact)
                .eq("post_id", value: postId.uuidString)
                .execute()
            let userRes = try await client.from("likes")
                .select("id")
                .eq("post_id", value: postId.uuidString)
                .eq("user_id", value: userId.uuidString)
                .limit(1)
                .execute()
            return SupabaseManager.PostLikeInfo(
                likeCount: countRes.count ?? 0,
                isLikedByCurrentUser: !userRes.data.isEmpty
            )
        }
    }

    // MARK: - Create Post
    func createPost(
        backImageData: Data,
        frontImageData: Data?,
        visionId: UUID,
        visionCaptureId: UUID?
    ) async throws {
        guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }
        let postId = UUID().uuidString.lowercased()
        let uploaded = try await storageService.uploadImages(
            backImageData: backImageData,
            frontImageData: frontImageData,
            userId: user.id,
            postId: postId
        )

        let expiry = Date(timeIntervalSinceNow: 30 * 24 * 60 * 60)
        let iso = ISO8601DateFormatter().string(from: expiry)

        struct PostInsertPayload: Encodable {
            let user_id: String
            let vision_id: String
            let image_url_back: String
            let image_url_front: String?
            let expires_at: String?
            let vision_capture_id: String?
        }
        let payload = PostInsertPayload(
            user_id: user.id.uuidString,
            vision_id: visionId.uuidString,
            image_url_back: uploaded.backURL.absoluteString,
            image_url_front: uploaded.frontURL?.absoluteString,
            expires_at: iso,
            vision_capture_id: visionCaptureId?.uuidString.lowercased()
        )
        let _ = try await client.from("posts").insert(payload).execute()
    }

    // MARK: - Lists
    func fetchFriendsPosts(limit: Int = 50, offset: Int = 0) async throws -> [SupabaseManager.PostModel] {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .order("created_at", ascending: false)
            .range(from: offset, to: offset + max(0, limit - 1))
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    func fetchAllPosts(limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    func fetchTodaysPosts(for visionId: UUID, userId: UUID, limit: Int = 50, offset: Int = 0) async throws -> [SupabaseManager.PostModel] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .eq("user_id", value: userId.uuidString)
            .eq("vision_id", value: visionId.uuidString)
            .gte("created_at", value: ISO8601DateFormatter().string(from: startOfDay))
            .lt("created_at", value: ISO8601DateFormatter().string(from: endOfDay))
            .order("created_at", ascending: false)
            .range(from: offset, to: offset + max(0, limit - 1))
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    // Fetch today's posts for a habit limited to a set of users (e.g., current user + friends)
    func fetchTodaysPostsForUsers(visionId: UUID, userIds: [UUID], limit: Int = 50, offset: Int = 0) async throws -> [SupabaseManager.PostModel] {
        guard !userIds.isEmpty else { return [] }
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        let idStrings = userIds.map { $0.uuidString }
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .eq("vision_id", value: visionId.uuidString)
            .in("user_id", values: idStrings)
            .gte("created_at", value: ISO8601DateFormatter().string(from: startOfDay))
            .lt("created_at", value: ISO8601DateFormatter().string(from: endOfDay))
            .order("created_at", ascending: false)
            .range(from: offset, to: offset + max(0, limit - 1))
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    func fetchUserPosts(userId: UUID, limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    func fetchMostRecentPost(visionId: UUID, userId: UUID) async throws -> SupabaseManager.PostModel? {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .eq("vision_id", value: visionId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
        let decoder = JSONDecoder.tv()
        let posts = try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
        return posts.first
    }

    func fetchVisionPosts(visionId: UUID, userId: UUID, limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .eq("vision_id", value: visionId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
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
        let likesData: Data
        if let captureId = visionCaptureId {
            let response = try await client.from("likes")
                .select("user_id,created_at")
                .eq("vision_capture_id", value: captureId.uuidString)
                .order("created_at", ascending: false)
                .limit(limit)
                .execute()
            likesData = response.data
        } else {
            let response = try await client.from("likes")
                .select("user_id,created_at")
                .eq("post_id", value: postId.uuidString)
                .order("created_at", ascending: false)
                .limit(limit)
                .execute()
            likesData = response.data
        }

        guard !likesData.isEmpty,
              let likesArr = try? JSONSerialization.jsonObject(with: likesData) as? [[String: Any]] else { return [] }

        let userIds: [String] = Array(Set(likesArr.compactMap { ($0["user_id"] as? String)?.lowercased() }))
        if userIds.isEmpty { return [] }

        let profilesRes = try await client.from("user_profiles")
            .select("id,username,displayName,profile_image_url")
            .in("id", values: userIds)
            .execute()

        let decoder = JSONDecoder.tv()
        let users = try decoder.decode([SupabaseManager.UserSearchResult].self, from: profilesRes.data)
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

        let _ = try await client.from("posts")
            .delete()
            .eq("id", value: postId.uuidString)
            .execute()

        var pathsToRemove: [String] = []
        if let path = extractStoragePath(from: post.image_url_back, bucket: "posts") { pathsToRemove.append(path) }
        if let front = post.image_url_front, let path = extractStoragePath(from: front, bucket: "posts") { pathsToRemove.append(path) }
        if !pathsToRemove.isEmpty {
            _ = try? await client.storage.from("posts").remove(paths: pathsToRemove)
        }
    }

    private func extractStoragePath(from publicURL: String, bucket: String) -> String? {
        guard let range = publicURL.range(of: "/storage/v1/object/public/\(bucket)/") else { return nil }
        let path = String(publicURL[range.upperBound...])
        return path.isEmpty ? nil : path
    }

}

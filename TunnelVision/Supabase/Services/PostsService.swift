import Foundation
import Supabase
import UIKit
import Realtime

final class PostsService {
    private let client: SupabaseClient
    private let getCurrentUser: () -> (id: UUID, profileId: UUID)?
    private var likesChannel: RealtimeChannelV2?

    init(client: SupabaseClient, getCurrentUser: @escaping () -> (id: UUID, profileId: UUID)?) {
        self.client = client
        self.getCurrentUser = getCurrentUser
    }

    func likePost(postId: UUID) async throws {
        guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }
        // Unconditional insert; rely on unique index to prevent duplicates
        struct LikePayload: Encodable { let post_id: String; let user_id: String }
        let payload = LikePayload(post_id: postId.uuidString, user_id: user.id.uuidString)
        let _ = try await client.from("likes").insert(payload).execute()
    }

    func unlikePost(postId: UUID) async throws {
        guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }
        let _ = try await client.from("likes")
            .delete()
            .eq("post_id", value: postId.uuidString)
            .eq("user_id", value: user.id.uuidString)
            .execute()
    }

    func fetchLikeInfo(postId: UUID, userId: UUID) async throws -> SupabaseManager.PostLikeInfo {
        let countRes = try await client.from("likes")
            .select("id", head: false, count: .exact)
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

    // MARK: - Create Post
    func createPost(backImageData: Data, frontImageData: Data, visionId: UUID, caption: String?) async throws {
        guard let user = getCurrentUser() else { throw ServiceError.notAuthenticated }
        let postId = UUID().uuidString.lowercased()
        let userIdString = user.id.uuidString.lowercased()
        let backFileName = "\(userIdString)/posts/\(postId)_back.jpg"
        let frontFileName = "\(userIdString)/posts/\(postId)_front.jpg"

        // Upload originals with long-lived cache headers
        let cacheControl = "public, max-age=604800, s-maxage=604800, immutable"
        try await client.storage.from("posts").upload(
            backFileName,
            data: backImageData,
            options: .init(cacheControl: cacheControl, contentType: "image/jpeg", upsert: true)
        )
        try await client.storage.from("posts").upload(
            frontFileName,
            data: frontImageData,
            options: .init(cacheControl: cacheControl, contentType: "image/jpeg", upsert: true)
        )

        let backURL = try client.storage.from("posts").getPublicURL(path: backFileName)
        let frontURL = try client.storage.from("posts").getPublicURL(path: frontFileName)

        // Compute expiry for unpinned posts: now + 30 days
        let expiry = Date(timeIntervalSinceNow: 30 * 24 * 60 * 60)
        let iso = ISO8601DateFormatter().string(from: expiry)

        struct PostInsertPayload: Encodable {
            let user_id: String
            let vision_id: String
            let image_url_back: String
            let image_url_front: String
            let caption: String?
            let is_pinned: Bool
            let expires_at: String?
        }
        let payload = PostInsertPayload(
            user_id: user.id.uuidString,
            vision_id: visionId.uuidString,
            image_url_back: backURL.absoluteString,
            image_url_front: frontURL.absoluteString,
            caption: caption,
            is_pinned: false,
            expires_at: iso
        )
        let _ = try await client.from("posts").insert(payload).execute()
    }

    // MARK: - Lists
    func fetchFriendsPosts(limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,caption,created_at,is_pinned")
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601Compatible()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    func fetchAllPosts(limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,caption,created_at,is_pinned")
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601Compatible()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    func fetchTodaysPosts(for visionId: UUID, userId: UUID, limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,caption,created_at")
            .eq("user_id", value: userId.uuidString)
            .eq("vision_id", value: visionId.uuidString)
            .gte("created_at", value: ISO8601DateFormatter().string(from: startOfDay))
            .lt("created_at", value: ISO8601DateFormatter().string(from: endOfDay))
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601Compatible()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    func fetchUserPosts(userId: UUID, limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,caption,created_at,is_pinned")
            .eq("user_id", value: userId.uuidString)
            .order("is_pinned", ascending: false)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601Compatible()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    func fetchMostRecentPost(visionId: UUID, userId: UUID) async throws -> SupabaseManager.PostModel? {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,caption,created_at,is_pinned")
            .eq("vision_id", value: visionId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601Compatible()
        let posts = try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
        return posts.first
    }

    func fetchVisionPosts(visionId: UUID, userId: UUID, limit: Int = 50) async throws -> [SupabaseManager.PostModel] {
        let res = try await client.from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,caption,created_at,is_pinned")
            .eq("vision_id", value: visionId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601Compatible()
        return try decoder.decode([SupabaseManager.PostModel].self, from: res.data)
    }

    // MARK: - Realtime Likes
    func startLikesStream(postId: UUID, onChange: @escaping () -> Void) {
        if let channel = likesChannel { Task { await channel.unsubscribe() }; likesChannel = nil }
        let pid = postId.uuidString.lowercased()
        let channel = client.realtimeV2.channel("likes-\(pid)")
        channel.onPostgresChange(InsertAction.self, schema: "public", table: "likes", filter: "post_id=eq.\(pid)") { _ in onChange() }
        channel.onPostgresChange(DeleteAction.self, schema: "public", table: "likes", filter: "post_id=eq.\(pid)") { _ in onChange() }
        likesChannel = channel
        Task { try? await channel.subscribeWithError() }
    }

    func stopLikesStream() {
        if let channel = likesChannel { Task { await channel.unsubscribe() }; likesChannel = nil }
    }

    // MARK: - Likers list
    func fetchPostLikers(postId: UUID, limit: Int = 30) async throws -> [SupabaseManager.UserSearchResult] {
        // 1) Fetch user_ids who liked the post (most recent first)
        let likesRes = try await client.from("likes")
            .select("user_id,created_at")
            .eq("post_id", value: postId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()

        guard !likesRes.data.isEmpty,
              let likesArr = try? JSONSerialization.jsonObject(with: likesRes.data) as? [[String: Any]] else { return [] }

        let userIds: [String] = Array(Set(likesArr.compactMap { ($0["user_id"] as? String)?.lowercased() }))
        if userIds.isEmpty { return [] }

        // 2) Fetch profiles for those users
        let profilesRes = try await client.from("user_profiles")
            .select("id,username,displayName,profile_image_url")
            .in("id", values: userIds)
            .execute()

        let decoder = JSONDecoder()
        return try decoder.decode([SupabaseManager.UserSearchResult].self, from: profilesRes.data)
    }

    // MARK: - Delete Post (row + storage images)
    func deletePost(post: SupabaseManager.PostModel) async throws {
        guard let _ = getCurrentUser() else { throw ServiceError.notAuthenticated }
        guard let postId = post.id else { throw NSError(domain: "PostsService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Missing post id"]) }

        // Delete the database row first (RLS should ensure only owner can delete)
        let _ = try await client.from("posts")
            .delete()
            .eq("id", value: postId.uuidString)
            .execute()

        // Best-effort: remove images from storage if paths can be derived from public URLs
        var pathsToRemove: [String] = []
        if let path = extractStoragePath(from: post.image_url_back, bucket: "posts") { pathsToRemove.append(path) }
        if let path = extractStoragePath(from: post.image_url_front, bucket: "posts") { pathsToRemove.append(path) }
        if !pathsToRemove.isEmpty {
            _ = try? await client.storage.from("posts").remove(paths: pathsToRemove)
        }
    }

    private func extractStoragePath(from publicURL: String, bucket: String) -> String? {
        // Example: https://<project>.supabase.co/storage/v1/object/public/posts/user/abc.jpg
        guard let range = publicURL.range(of: "/storage/v1/object/public/\(bucket)/") else { return nil }
        let path = String(publicURL[range.upperBound...])
        return path.isEmpty ? nil : path
    }

    // MARK: - Pin Post
    func pinPost(postId: UUID, isPinned: Bool = true) async throws {
        guard let _ = getCurrentUser() else { throw ServiceError.notAuthenticated }
        if isPinned {
            // Use far-future expiry to represent "no expiry" without needing NULL
            let farFuture = "9999-12-31T00:00:00Z"
            let _ = try await client.from("posts")
                .update(["is_pinned": true])
                .eq("id", value: postId.uuidString)
                .execute()
            let _ = try await client.from("posts")
                .update(["expires_at": farFuture])
                .eq("id", value: postId.uuidString)
                .execute()
        } else {
            // Set expiry to 30 days from now when unpinning
            let expiry = Date(timeIntervalSinceNow: 30 * 24 * 60 * 60)
            let iso = ISO8601DateFormatter().string(from: expiry)
            let _ = try await client.from("posts")
                .update(["is_pinned": false])
                .eq("id", value: postId.uuidString)
                .execute()
            let _ = try await client.from("posts")
                .update(["expires_at": iso])
                .eq("id", value: postId.uuidString)
                .execute()
        }
    }
}

private extension JSONDecoder.DateDecodingStrategy {
    static func iso8601Compatible() -> JSONDecoder.DateDecodingStrategy { .custom { decoder in
        let container = try decoder.singleValueContainer()
        let dateString = try container.decode(String.self)
        let formatters: [Any] = [
            ISO8601DateFormatter(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"; f.timeZone = .init(secondsFromGMT: 0); return f
            }(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'Z'"; f.timeZone = .init(secondsFromGMT: 0); return f
            }(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"; f.timeZone = .init(secondsFromGMT: 0); return f
            }(),
            {
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"; f.timeZone = .init(secondsFromGMT: 0); return f
            }()
        ]
        for formatter in formatters {
            if let iso = formatter as? ISO8601DateFormatter, let d = iso.date(from: dateString) { return d }
            if let df = formatter as? DateFormatter, let d = df.date(from: dateString) { return d }
        }
        return Date()
    }}
}

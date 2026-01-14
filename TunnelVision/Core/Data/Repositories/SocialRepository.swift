import Supabase
import Foundation


public final class SocialRepository: SocialRepositoryProtocol {
    private let client: SupabaseClient
    private static let iso8601Formatter = ISO8601DateFormatter()
    
    public init(client: SupabaseClient) {
        self.client = client
    }
    
    // MARK: - Comments
    public func insertComment(postId: UUID, userId: UUID, text: String, visionCaptureId: UUID?) async throws -> CommentRow {
        let response = try await client
            .from("comments")
            .insert([
                "post_id": postId.uuidString,
                "user_id": userId.uuidString.lowercased(),
                "comment_text": text,
                "vision_capture_id": visionCaptureId?.uuidString.lowercased()
            ])
            .select("id, post_id, user_id, comment_text, created_at")
            .single()
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode(CommentRow.self, from: response.data)
    }

    public func fetchComments(postId: UUID, visionCaptureId: UUID?, beforeCreatedAtISO: String?, limit: Int) async throws -> [CommentWithProfileRow] {
        var query = client
            .from("comments")
            .select("""
                id, post_id, user_id, comment_text, created_at,
                user_profiles!inner(displayName, username, profile_image_url)
            """)

        if let captureId = visionCaptureId {
            let captureValue = captureId.uuidString.lowercased()
            let postValue = postId.uuidString.lowercased()
            let legacyClause = "and(vision_capture_id.is.null,post_id.eq.\(postValue))"
            let filter = "vision_capture_id.eq.\(captureValue),\(legacyClause)"
            query = query.or(filter)
        } else {
            query = query.eq("post_id", value: postId.uuidString.lowercased())
        }

        if let before = beforeCreatedAtISO {
            query = query.lt("created_at", value: before)
        }

        let response = try await query
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([CommentWithProfileRow].self, from: response.data)
    }

    public func countComments(postId: UUID, visionCaptureId: UUID?) async throws -> Int {
        var query = client
            .from("comments")
            .select("id", head: true, count: .exact)

        if let captureId = visionCaptureId {
            let captureValue = captureId.uuidString.lowercased()
            let postValue = postId.uuidString.lowercased()
            let legacyClause = "and(vision_capture_id.is.null,post_id.eq.\(postValue))"
            let filter = "vision_capture_id.eq.\(captureValue),\(legacyClause)"
            query = query.or(filter)
        } else {
            query = query.eq("post_id", value: postId.uuidString.lowercased())
        }

        let response = try await query.execute()
        return response.count ?? 0
    }

    public func deleteComment(commentId: UUID, userId: UUID) async throws {
        try await client
            .from("comments")
            .delete()
            .eq("id", value: commentId.uuidString)
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
    }

    // MARK: - Posts
    public func fetchPost(id: UUID) async throws -> PostRow {
        let response = try await client
            .from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .eq("id", value: id.uuidString)
            .single()
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode(PostRow.self, from: response.data)
    }

    public func fetchPosts(userId: UUID, captureId: UUID) async throws -> [PostRow] {
        let response = try await client
            .from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_capture_id", value: captureId.uuidString.lowercased())
            .order("created_at", ascending: false)
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([PostRow].self, from: response.data)
    }

    public func fetchPosts(visionId: UUID?, userId: UUID?, userIds: [UUID]?, startAt: Date?, endAt: Date?, limit: Int, offset: Int) async throws -> [PostRow] {
        var query = client
            .from("posts")
            .select("id,user_id,vision_id,image_url_back,image_url_front,created_at,vision_capture_id")

        if let vid = visionId {
            query = query.eq("vision_id", value: vid.uuidString)
        }
        if let uid = userId {
            query = query.eq("user_id", value: uid.uuidString)
        }
        if let uids = userIds {
            query = query.in("user_id", values: uids.map { $0.uuidString })
        }
        if let start = startAt {
            query = query.gte("created_at", value: Self.iso8601Formatter.string(from: start))
        }
        if let end = endAt {
            query = query.lt("created_at", value: Self.iso8601Formatter.string(from: end))
        }

        let response = try await query
            .order("created_at", ascending: false)
            .range(from: offset, to: offset + max(0, limit - 1))
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([PostRow].self, from: response.data)
    }

    public func insertPost(userId: UUID, visionId: UUID, backURL: String, frontURL: String?, expiresAt: String?, visionCaptureId: UUID?) async throws {
        struct PostInsert: Encodable {
            let user_id: String
            let vision_id: String
            let image_url_back: String
            let image_url_front: String?
            let expires_at: String?
            let vision_capture_id: String?
        }
        let payload = PostInsert(
            user_id: userId.uuidString,
            vision_id: visionId.uuidString,
            image_url_back: backURL,
            image_url_front: frontURL,
            expires_at: expiresAt,
            vision_capture_id: visionCaptureId?.uuidString.lowercased()
        )
        _ = try await client.from("posts").insert(payload).execute()
    }

    public func deletePost(postId: UUID) async throws {
        _ = try await client
            .from("posts")
            .delete()
            .eq("id", value: postId.uuidString)
            .execute()
    }

    public func updatePostCaptureId(postId: UUID, captureId: UUID) async throws {
        _ = try await client
            .from("posts")
            .update(["vision_capture_id": captureId.uuidString.lowercased()])
            .eq("id", value: postId.uuidString.lowercased())
            .execute()
    }

    public func fetchVisionPostsLite(userId: UUID, startAt: Date, endAt: Date) async throws -> [VisionPostLiteRow] {
        let response = try await client
            .from("posts")
            .select("vision_id,created_at")
            .eq("user_id", value: userId.uuidString)
            .gte("created_at", value: Self.iso8601Formatter.string(from: startAt))
            .lt("created_at", value: Self.iso8601Formatter.string(from: endAt))
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([VisionPostLiteRow].self, from: response.data)
    }

    public func getPostImageURL(path: String) throws -> URL {
        try client.storage.from("posts").getPublicURL(path: path)
    }

    public func deletePostImage(path: String) async throws {
        _ = try await client.storage.from("posts").remove(paths: [path])
    }

    public func uploadPostImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {
        try await client.storage.from("posts").upload(
            path,
            data: data,
            options: .init(cacheControl: cacheControl, contentType: contentType, upsert: true)
        )
    }

    // MARK: - Likes
    public func createLike(postId: UUID, userId: UUID) async throws -> DBLike {
        let response = try await client
            .from("likes")
            .insert([
                "post_id": postId.uuidString,
                "user_id": userId.uuidString
            ])
            .select()
            .single()
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode(DBLike.self, from: response.data)
    }

    public func deleteLike(postId: UUID, userId: UUID) async throws {
        _ = try await client
            .from("likes")
            .delete()
            .eq("post_id", value: postId.uuidString)
            .eq("user_id", value: userId.uuidString)
            .execute()
    }

    public func checkLikeExists(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws -> Bool {
        var query = client.from("likes").select("id", head: true, count: .exact)
        if let captureId = visionCaptureId {
            query = query.eq("vision_capture_id", value: captureId.uuidString)
        } else if let pid = postId {
            query = query.eq("post_id", value: pid.uuidString)
        }
        query = query.eq("user_id", value: userId.uuidString)
        let response = try await query.execute()
        return (response.count ?? 0) > 0
    }

    public func insertLike(postId: UUID, userId: UUID, visionCaptureId: UUID?) async throws {
        _ = try await client.from("likes").insert([
            "post_id": postId.uuidString,
            "user_id": userId.uuidString,
            "vision_capture_id": visionCaptureId?.uuidString
        ]).execute()
    }

    public func deleteLike(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws {
        var query = client.from("likes").delete().eq("user_id", value: userId.uuidString)
        if let captureId = visionCaptureId {
            query = query.eq("vision_capture_id", value: captureId.uuidString)
        } else if let pid = postId {
            query = query.eq("post_id", value: pid.uuidString)
        }
        _ = try await query.execute()
    }

    public func fetchLikeInfo(postId: UUID?, visionCaptureId: UUID?, userId: UUID) async throws -> (count: Int, isLiked: Bool) {
        var countQueryBuilder = client.from("likes").select("id", count: .exact)
        var userQueryBuilder = client.from("likes").select("id").eq("user_id", value: userId.uuidString)
        
        if let captureId = visionCaptureId {
            countQueryBuilder = countQueryBuilder.eq("vision_capture_id", value: captureId.uuidString)
            userQueryBuilder = userQueryBuilder.eq("vision_capture_id", value: captureId.uuidString)
        } else if let pid = postId {
            countQueryBuilder = countQueryBuilder.eq("post_id", value: pid.uuidString)
            userQueryBuilder = userQueryBuilder.eq("post_id", value: pid.uuidString)
        }
        
        let finalCountQuery = countQueryBuilder.limit(0)
        let finalUserQuery = userQueryBuilder.limit(1)
        
        async let countRes = finalCountQuery.execute()
        async let userRes = finalUserQuery.execute()
        
        let (c, u) = try await (countRes, userRes)
        return (c.count ?? 0, !u.data.isEmpty)
    }

    public func fetchLikes(postId: UUID, limit: Int) async throws -> [DBLike] {
        let response = try await client
            .from("likes")
            .select("id,post_id,user_id,created_at")
            .eq("post_id", value: postId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([DBLike].self, from: response.data)
    }

    public func fetchLikesByCaptures(captureIds: [UUID]) async throws -> [CaptureLikeSummaryRow] {
        guard !captureIds.isEmpty else { return [] }
        let response = try await client
            .from("likes")
            .select("vision_capture_id,user_id")
            .in("vision_capture_id", values: captureIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([CaptureLikeSummaryRow].self, from: response.data)
    }

    public func fetchLikesByPosts(postIds: [UUID]) async throws -> [PostLikeSummaryRow] {
        guard !postIds.isEmpty else { return [] }
        let response = try await client
            .from("likes")
            .select("post_id,user_id")
            .in("post_id", values: postIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([PostLikeSummaryRow].self, from: response.data)
    }

    // MARK: - Activity/Notifications
    public func fetchRecentLikes(ownerId: UUID, since: Date) async throws -> [ActivityLikeRow] {
        let iso = Self.iso8601Formatter.string(from: since)
        let response = try await client
            .from("likes")
            .select("user_id, created_at, post_id, posts!inner(user_id), user_profiles!inner(username,displayName,profile_image_url)")
            .gte("created_at", value: iso)
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([ActivityLikeRow].self, from: response.data)
    }

    public func fetchRecentComments(ownerId: UUID, since: Date) async throws -> [ActivityCommentRow] {
        let iso = Self.iso8601Formatter.string(from: since)
        let response = try await client
            .from("comments")
            .select("comment_text, created_at, user_id, post_id, posts!inner(user_id), user_profiles!inner(username,displayName,profile_image_url)")
            .gte("created_at", value: iso)
            .order("created_at", ascending: false)
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([ActivityCommentRow].self, from: response.data)
    }

    public func fetchRecentBoosts(ownerId: UUID, since: Date) async throws -> [ActivityBoostRow] {
        let iso = Self.iso8601Formatter.string(from: since)
        let response = try await client
            .from("boosts")
            .select("booster_id, created_at, user_id, user_profiles!inner(id,username,displayName,profile_image_url)")
            .eq("user_id", value: ownerId.uuidString)
            .gte("created_at", value: iso)
            .order("created_at", ascending: false)
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([ActivityBoostRow].self, from: response.data)
    }

    public func fetchPostLikers(postId: UUID?, visionCaptureId: UUID?, limit: Int) async throws -> [UserProfileRow] {
        var query = client.from("likes").select("user_id,created_at")
        
        if let captureId = visionCaptureId {
            query = query.eq("vision_capture_id", value: captureId.uuidString)
        } else if let pid = postId {
            query = query.eq("post_id", value: pid.uuidString)
        }
        
        let likesRes = try await query
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            
        struct LikeRow: Decodable { let user_id: UUID }
        let decoder = JSONDecoder.tv()
        let likes = try decoder.decode([LikeRow].self, from: likesRes.data)
        let userIds = Array(Set(likes.map { $0.user_id.uuidString.lowercased() }))
        
        if userIds.isEmpty { return [] }
        
        let profilesRes = try await client
            .from("user_profiles")
            .select("id,username,displayName,profile_image_url")
            .in("id", values: userIds)
            .execute()
            
        return try decoder.decode([UserProfileRow].self, from: profilesRes.data)
    }

    // MARK: - Friends
    public func fetchAcceptedFriends(userId: UUID) async throws -> [FriendshipRow] {
        let userIdStr = userId.uuidString.lowercased()
        
        // Outgoing: viewer is requester
        let outgoing = try await client
            .from("friends")
            .select("addressee_id")
            .eq("requester_id", value: userIdStr)
            .eq("status", value: "accepted")
            .execute()
        
        // Incoming: viewer is addressee
        let incoming = try await client
            .from("friends")
            .select("requester_id")
            .eq("addressee_id", value: userIdStr)
            .eq("status", value: "accepted")
            .execute()
            
        let decoder = JSONDecoder.tv()
        let outRows = try decoder.decode([FriendshipRow].self, from: outgoing.data)
        let inRows = try decoder.decode([FriendshipRow].self, from: incoming.data)
        
        return outRows + inRows
    }

    public func fetchFriendship(userId1: UUID, userId2: UUID) async throws -> DBFriend? {
        let uid1 = userId1.uuidString.lowercased()
        let uid2 = userId2.uuidString.lowercased()
        let response = try await client
            .from("friends")
            .select()
            .or("and(requester_id.eq.\(uid1),addressee_id.eq.\(uid2)),and(requester_id.eq.\(uid2),addressee_id.eq.\(uid1))")
            .execute()
            
        let rows = try JSONDecoder.tv().decode([DBFriend].self, from: response.data)
        return rows.first
    }

    public func deleteFriendship(id: UUID) async throws {
        _ = try await client
            .from("friends")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func insertFriendRequest(requesterId: UUID, addresseeId: UUID, status: String) async throws {
        let payload = [
            "requester_id": requesterId.uuidString.lowercased(),
            "addressee_id": addresseeId.uuidString.lowercased(),
            "status": status
        ]
        _ = try await client
            .from("friends")
            .insert(payload)
            .execute()
    }

    public func updateFriendshipStatus(id: UUID, status: String) async throws {
        _ = try await client
            .from("friends")
            .update(["status": status])
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func updateFriendship(id: UUID, status: String, requesterId: UUID, addresseeId: UUID) async throws {
        let payload = [
            "status": status,
            "requester_id": requesterId.uuidString.lowercased(),
            "addressee_id": addresseeId.uuidString.lowercased()
        ]
        _ = try await client
            .from("friends")
            .update(payload)
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func fetchPendingFriendRequests(userId: UUID) async throws -> [FriendRow] {
        let response = try await client
            .from("friends")
            .select()
            .eq("addressee_id", value: userId.uuidString.lowercased())
            .eq("status", value: "pending")
            .execute()
            
        return try JSONDecoder.tv().decode([FriendRow].self, from: response.data)
    }

    // MARK: - Boosts
    public func tapBoost(visionId: UUID, targetUserId: UUID, boosterId: UUID) async throws {
        struct TapParams: Encodable {
            let vision_uuid: String
            let target_user_uuid: String
            let booster_uuid: String
        }
        let params = TapParams(
            vision_uuid: visionId.uuidString,
            target_user_uuid: targetUserId.uuidString,
            booster_uuid: boosterId.uuidString
        )
        _ = try await client.rpc("tap_boost", params: params).execute()
    }

    public func fetchBoosts(targetUserId: UUID, dayKey: String, habitIds: [UUID]) async throws -> [BoostRow] {
        let response = try await client
            .from("boosts")
            .select("booster_id")
            .eq("user_id", value: targetUserId.uuidString)
            .eq("day_key", value: dayKey)
            .in("vision_id", values: habitIds.map { $0.uuidString })
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([BoostRow].self, from: response.data)
    }

    public func fetchBoostsByUsers(userIds: [UUID], dayKey: String) async throws -> [BoostFullRow] {
        guard !userIds.isEmpty else { return [] }
        let response = try await client
            .from("boosts")
            .select("vision_id,user_id,booster_id,day_key,created_at")
            .eq("day_key", value: dayKey)
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([BoostFullRow].self, from: response.data)
    }

}

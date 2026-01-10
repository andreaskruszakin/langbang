import Supabase
import Foundation

public final class Repository: RepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - Comments
    public func insertComment(
        postId: UUID,
        userId: UUID,
        text: String,
        visionCaptureId: UUID?
    ) async throws -> CommentRow {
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

    public func fetchComments(
        postId: UUID,
        visionCaptureId: UUID?,
        beforeCreatedAtISO: String?,
        limit: Int
    ) async throws -> [CommentWithProfileRow] {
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

    public func countComments(
        postId: UUID,
        visionCaptureId: UUID?
    ) async throws -> Int {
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

    public func deleteComment(
        commentId: UUID,
        userId: UUID
    ) async throws {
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

    public func insertPost(
        userId: UUID,
        visionId: UUID,
        backURL: String,
        frontURL: String?,
        expiresAt: String?,
        visionCaptureId: UUID?
    ) async throws {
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

    public func fetchPosts(
        visionId: UUID?,
        userId: UUID?,
        userIds: [UUID]?,
        startAt: Date?,
        endAt: Date?,
        limit: Int,
        offset: Int
    ) async throws -> [PostRow] {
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
            query = query.gte("created_at", value: ISO8601DateFormatter().string(from: start))
        }
        if let end = endAt {
            query = query.lt("created_at", value: ISO8601DateFormatter().string(from: end))
        }

        let response = try await query
            .order("created_at", ascending: false)
            .range(from: offset, to: offset + max(0, limit - 1))
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([PostRow].self, from: response.data)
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

    public func startHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date) async throws {
        struct StartOccParams: Encodable {
            let habit_id: String
            let day_key: String
            let start_at: String
        }
        let params = StartOccParams(
            habit_id: habitId.uuidString.lowercased(),
            day_key: dayKey,
            start_at: HabitDateFormatter.iso8601.string(from: startAt)
        )
        _ = try await client.rpc("start_habit_occurrence", params: params).execute()
    }

    public func startHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date) async throws {
        struct Params: Encodable {
            let habit_id: String
            let day_key: String
            let start_at: String
        }
        let params = Params(
            habit_id: habitId.uuidString,
            day_key: dayKey,
            start_at: HabitDateFormatter.iso8601.string(from: startAt)
        )
        try await client.rpc("start_habit_occurrence", params: params).execute()
    }

    public func fetchHabitOccurrenceEtag(habitId: UUID, dayKey: String) async throws -> Date? {
        struct ProgressNested: Decodable { let updated_at: Date? }
        struct EtagRow: Decodable {
            let updated_at: Date?
            let habit_progress: [ProgressNested]?
        }
        let res = try await client
            .from("habit_occurrences")
            .select("""
                updated_at,
                habit_progress:habit_progress (
                    updated_at
                )
            """)
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()
        let dec = JSONDecoder.tv()
        dec.dateDecodingStrategy = .tv_iso8601Compatible
        let rows = try dec.decode([EtagRow].self, from: res.data)
        guard let row = rows.first else { return nil }
        let progressEtag = row.habit_progress?.compactMap { $0.updated_at }.max()
        return [row.updated_at, progressEtag].compactMap { $0 }.max()
    }

    public func fetchScheduleHabits(userId: UUID) async throws -> [ScheduleHabitRow] {
        let response = try await client
            .from("habits")
            .select("id,title,frequency_type,timezone,habit_schedule(from_time,to_time),habit_recurrence_days(dow)")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("habit_type", value: "schedule")
            .execute()
        
        return try JSONDecoder.tv().decode([ScheduleHabitRow].self, from: response.data)
    }

    public func fetchActiveTimerOccurrences(userId: UUID) async throws -> [TimerOccurrenceRow] {
        let res = try await client
            .from("habit_occurrences")
            .select("""
                id,
                habit_id,
                day_key,
                start_at,
                habits!inner(title,habit_type,habit_timer(duration_seconds)),
                habit_progress(completed,is_skipped)
            """)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .eq("habits.habit_type", value: "timer")
            .not("start_at", operator: .is, value: "null")
            .execute()
        
        return try JSONDecoder.tv().decode([TimerOccurrenceRow].self, from: res.data)
    }

    public func upsertHabitProgress(
        habitId: UUID,
        dayKey: String,
        value: Double,
        unit: String,
        completed: Bool
    ) async throws {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_value: Double
            let p_unit: String
            let p_completed: Bool
        }
        
        let params = Params(
            p_habit_id: habitId.uuidString.lowercased(),
            p_day_key: dayKey,
            p_value: value,
            p_unit: unit,
            p_completed: completed
        )
        
        _ = try await client.rpc("upsert_habit_progress", params: params).execute()
    }

    public func fetchHabitOccurrences(
        habitId: UUID,
        fromDayKey: String,
        toDayKey: String
    ) async throws -> [HabitOccurrenceRow] {
        let response = try await client.from("habit_occurrences")
            .select("id,habit_id,day_key,start_at,end_at")
            .eq("habit_id", value: habitId.uuidString)
            .gte("day_key", value: fromDayKey)
            .lte("day_key", value: toDayKey)
            .order("day_key", ascending: true)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitOccurrenceRow].self, from: response.data)
    }

    public func upsertHabitOccurrence(
        habitId: UUID,
        dayKey: String,
        startAt: Date?
    ) async throws -> HabitOccurrenceRow {
        struct Insert: Encodable { let habit_id: String; let day_key: String; let start_at: String? }
        let start = startAt.map { ISO8601DateFormatter().string(from: $0) }
        let payload = Insert(habit_id: habitId.uuidString, day_key: dayKey, start_at: start)
        
        _ = try? await client.from("habit_occurrences").insert(payload).execute()
        
        let response = try await client.from("habit_occurrences")
            .select()
            .eq("habit_id", value: habitId.uuidString)
            .eq("day_key", value: dayKey)
            .single()
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode(HabitOccurrenceRow.self, from: response.data)
    }

    public func updateHabitOccurrenceTimes(
        id: UUID,
        startAt: Date?,
        endAt: Date?
    ) async throws -> HabitOccurrenceRow {
        let iso = ISO8601DateFormatter()
        struct Update: Encodable { let start_at: String?; let end_at: String? }
        let payload = Update(
            start_at: startAt.map { iso.string(from: $0) },
            end_at: endAt.map { iso.string(from: $0) }
        )
        
        let response = try await client
            .from("habit_occurrences")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode(HabitOccurrenceRow.self, from: response.data)
    }

    public func deleteHabitOccurrence(id: UUID) async throws {
        _ = try await client.from("habit_occurrences")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }

    public func fetchVisionPostsLite(userId: UUID, startAt: Date, endAt: Date) async throws -> [VisionPostLiteRow] {
        let response = try await client
            .from("posts")
            .select("vision_id,created_at")
            .eq("user_id", value: userId.uuidString)
            .gte("created_at", value: ISO8601DateFormatter().string(from: startAt))
            .lt("created_at", value: ISO8601DateFormatter().string(from: endAt))
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([VisionPostLiteRow].self, from: response.data)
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
        var countQuery = client.from("likes").select("id", head: true, count: .exact)
        var userQuery = client.from("likes").select("id").eq("user_id", value: userId.uuidString).limit(1)
        
        if let captureId = visionCaptureId {
            countQuery = countQuery.eq("vision_capture_id", value: captureId.uuidString)
            userQuery = userQuery.eq("vision_capture_id", value: captureId.uuidString)
        } else if let pid = postId {
            countQuery = countQuery.eq("post_id", value: pid.uuidString)
            userQuery = userQuery.eq("post_id", value: pid.uuidString)
        }
        
        async let countRes = countQuery.execute()
        async let userRes = userQuery.execute()
        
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
        let iso = ISO8601DateFormatter().string(from: since)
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
        let iso = ISO8601DateFormatter().string(from: since)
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
        let iso = ISO8601DateFormatter().string(from: since)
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

    // MARK: - Profiles
    public func fetchUserProfile(id: UUID) async throws -> UserProfileRow {
        let response = try await client
            .from("user_profiles")
            .select("id,username,displayName,profile_image_url")
            .eq("id", value: id.uuidString.lowercased())
            .single()
            .execute()
        
        return try JSONDecoder.tv().decode(UserProfileRow.self, from: response.data)
    }

    public func fetchUserProfiles(ids: [UUID]) async throws -> [UserProfileRow] {
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("user_profiles")
            .select("id,username,displayName,profile_image_url")
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([UserProfileRow].self, from: response.data)
    }

    public func fetchFullProfiles(ids: [UUID]) async throws -> [UserProfileRow] {
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("user_profiles")
            .select("id,username,displayName,profile_image_url,createdAt,stats,show_habits_on_public_profile,is_premium")
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([UserProfileRow].self, from: response.data)
    }

    public func updateProfileDisplayName(userId: UUID, displayName: String) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["displayName": displayName])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func updateProfileUsername(userId: UUID, username: String) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["username": username])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func updateProfile(userId: UUID, username: String, displayName: String) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["username": username, "displayName": displayName])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func updateProfileShowHabits(userId: UUID, show: Bool) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["show_habits_on_public_profile": show])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func insertProfile(userId: UUID, username: String, displayName: String) async throws {
        _ = try await client
            .from("user_profiles")
            .insert([
                "id": userId.uuidString.lowercased(),
                "username": username,
                "displayName": displayName
            ])
            .execute()
    }

    public func updateProfileImageUrl(userId: UUID, url: String) async throws {
        _ = try await client
            .from("user_profiles")
            .update(["profile_image_url": url])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func checkProfileExists(userId: UUID) async throws -> Bool {
        let response = try await client
            .from("user_profiles")
            .select("id", head: true, count: .exact)
            .eq("id", value: userId.uuidString.lowercased())
            .limit(1)
            .execute()
        return (response.count ?? 0) > 0
    }

    public func checkUsernameAvailable(username: String) async throws -> Bool {
        let response = try await client
            .from("user_profiles")
            .select("username", head: true, count: .exact)
            .eq("username", value: username)
            .execute()
        return (response.count ?? 0) == 0
    }

    public func uploadProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {
        try await client.storage.from("profiles").upload(
            path,
            data: data,
            options: .init(cacheControl: cacheControl, contentType: contentType, upsert: true)
        )
    }

    public func getProfileImageURL(path: String) async throws -> URL {
        try client.storage.from("profiles").getPublicURL(path: path)
    }

    public func uploadPostImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {
        try await client.storage.from("posts").upload(
            path,
            data: data,
            options: .init(cacheControl: cacheControl, contentType: contentType, upsert: true)
        )
    }

    public func getPostImageURL(path: String) throws -> URL {
        try client.storage.from("posts").getPublicURL(path: path)
    }

    public func deletePostImage(path: String) async throws {
        _ = try await client.storage.from("posts").remove(paths: [path])
    }

    public func fetchProfileLite(userId: UUID) async throws -> UserProfileRow? {
        let response = try await client
            .from("user_profiles")
            .select("id,username,displayName")
            .eq("id", value: userId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        let rows = try JSONDecoder.tv().decode([UserProfileRow].self, from: response.data)
        return rows.first
    }

    public func fetchProfilesExtended(ids: [UUID]) async throws -> [UserProfileRow] {
        return try await fetchFullProfiles(ids: ids)
    }

    public func updateProfileInfo(userId: UUID, username: String, displayName: String) async throws {
        try await updateProfile(userId: userId, username: username, displayName: displayName)
    }

    public func updatePremiumStatus(userId: UUID, isPremium: Bool) async throws {
        try await client
            .from("user_profiles")
            .update(["is_premium": isPremium])
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
    }

    public func searchProfiles(query: String, limit: Int) async throws -> [UserProfileRow] {
        let response = try await client
            .from("user_profiles")
            .select()
            .or("username.ilike.%\(query)%,displayName.ilike.%\(query)%")
            .limit(limit)
            .execute()
            
        return try JSONDecoder.tv().decode([UserProfileRow].self, from: response.data)
    }

    // MARK: - Habits
    public func fetchHabitsHeader(ids: Set<UUID>) async throws -> [HabitHeaderRow] {
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("habits")
            .select("id,user_id,title,emoji,vision_group_id")
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()
        
        return try JSONDecoder.tv().decode([HabitHeaderRow].self, from: response.data)
    }

    public func fetchHabitsByUser(userIds: [UUID]) async throws -> [HabitHeaderRow] {
        guard !userIds.isEmpty else { return [] }
        let response = try await client
            .from("habits")
            .select("id,user_id,title,emoji,vision_group_id")
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitHeaderRow].self, from: response.data)
    }

    public func fetchHabits(userId: UUID) async throws -> [HabitRow] {
        let response = try await client.from("habits")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: false)
            .execute()
        return try JSONDecoder.tv().decode([HabitRow].self, from: response.data)
    }

    public func fetchDBHabits(userId: UUID, limit: Int? = nil) async throws -> [DBHabit] {
        var query = client.from("habits")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: false)
        
        if let limit = limit {
            query = query.limit(limit)
        }
        
        let response = try await query.execute()
        return try JSONDecoder.tv().decode([DBHabit].self, from: response.data)
    }

    public func countHabits(userId: UUID) async throws -> Int {
        let response = try await client
            .from("habits")
            .select("id", head: true, count: .exact)
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
        return response.count ?? 0
    }

    public func countHabitsInVision(userId: UUID, visionGroupId: UUID) async throws -> Int {
        let res = try await client
            .from("habits")
            .select("id", head: true, count: .exact)
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: visionGroupId.uuidString.lowercased())
            .execute()
        return res.count ?? 0
    }

    public func fetchHabitsInVision(userId: UUID, visionGroupId: UUID) async throws -> [DBHabit] {
        let res = try await client
            .from("habits")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: visionGroupId.uuidString.lowercased())
            .execute()
        return try JSONDecoder.tv().decode([DBHabit].self, from: res.data)
    }

    public func migrateHabitsToVision(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int {
        struct UpdateVision: Encodable { let vision_group_id: String }
        let res = try await client
            .from("habits")
            .update(UpdateVision(vision_group_id: toNewVisionId.uuidString.lowercased()))
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: fromOldVisionId.uuidString.lowercased())
            .select("id")
            .execute()
        let affected = try JSONDecoder.tv().decode([[String: String]].self, from: res.data)
        return affected.count
    }

    public func fetchHabitStatuses(userIds: [UUID], dayKey: String) async throws -> [HabitStatusRow] {
        guard !userIds.isEmpty else { return [] }
        let response = try await client
            .from("v_habits_in_progress")
            .select("habit_id,user_id,day_key,completed,start_at")
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .eq("day_key", value: dayKey)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitStatusRow].self, from: response.data)
    }

    public func fetchHabitStatuses(
        userIds: [UUID],
        completed: Bool,
        startDate: String,
        endDate: String
    ) async throws -> [HabitStatusRow] {
        guard !userIds.isEmpty else { return [] }
        let response = try await client
            .from("v_habits_in_progress")
            .select("habit_id,user_id,day_key,completed,start_at")
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .eq("completed", value: completed)
            .gte("day_key", value: startDate)
            .lte("day_key", value: endDate)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitStatusRow].self, from: response.data)
    }

    public func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitProgressRow] {
        let response = try await client
            .from("v_habits_in_progress")
            .select("user_id, completed")
            .in("user_id", values: userIds.map { $0.uuidString.lowercased() })
            .eq("completed", value: true)
            .gte("day_key", value: startKey)
            .lte("day_key", value: endKey)
            .execute()
            
        return try JSONDecoder.tv().decode([HabitProgressRow].self, from: response.data)
    }

    public func fetchCompletedDayKeys(userId: UUID, upToDayKey: String) async throws -> [String] {
        let response = try await client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
            .lte("day_key", value: upToDayKey)
            .execute()
            
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { $0.day_key }
    }

    public func fetchCompletedDayKeysByHabit(habitId: UUID) async throws -> [String] {
        let response = try await client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
            
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { $0.day_key }
    }

    public func fetchHabitsDoneToday(userId: UUID) async throws -> Int {
        let response = try await client
            .rpc("habits_done_today", params: ["user_uuid": userId.uuidString])
            .execute()
            
        if let dict = try JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
           let value = dict.first?["habits_done_today"] as? Int {
            return value
        }
        return 0
    }

    // MARK: - Vision Groups
    public func fetchVisionGroupMeta(id: UUID) async throws -> VisionGroupMetaRow? {
        let response = try await client
            .from("vision_groups")
            .select("id,name,emoji")
            .eq("id", value: id.uuidString.lowercased())
            .execute()
        
        let decoder = JSONDecoder.tv()
        let rows = try decoder.decode([VisionGroupMetaRow].self, from: response.data)
        return rows.first
    }

    public func fetchVisionGroupMetas(userId: UUID) async throws -> [VisionGroupMetaRow] {
        let response = try await client
            .from("vision_groups")
            .select("id,user_id,name,emoji")
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: false)
            .execute()
            
        return try JSONDecoder.tv().decode([VisionGroupMetaRow].self, from: response.data)
    }

    public func fetchVisionGroupsByHabits(habits: [HabitHeaderRow]) async throws -> [VisionGroupMetaRow] {
        let ids = Array(Set(habits.compactMap { $0.vision_group_id?.uuidString.lowercased() }))
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("vision_groups")
            .select("id,user_id,name,emoji")
            .in("id", values: ids)
            .execute()
            
        return try JSONDecoder.tv().decode([VisionGroupMetaRow].self, from: response.data)
    }

    public func countVisions(userId: UUID) async throws -> Int {
        let response = try await client
            .from("vision_groups")
            .select("id", head: true, count: .exact)
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
        return response.count ?? 0
    }

    public func upsertVisionGroup(id: UUID?, userId: UUID, name: String, emoji: String) async throws -> UUID {
        if let visionId = id {
            _ = try await client
                .from("vision_groups")
                .update([
                    "name": name,
                    "emoji": emoji
                ])
                .eq("id", value: visionId.uuidString)
                .execute()
            return visionId
        } else {
            let newId = UUID()
            _ = try await client
                .from("vision_groups")
                .insert([
                    "id": newId.uuidString,
                    "user_id": userId.uuidString,
                    "name": name,
                    "emoji": emoji
                ])
                .execute()
            return newId
        }
    }

    public func replaceVisionGroupBlocks(visionGroupId: UUID, blocks: [(itemType: String, identifiers: [String])]) async throws {
        _ = try await client
            .from("vision_group_blocks")
            .delete()
            .eq("vision_group_id", value: visionGroupId.uuidString)
            .execute()

        guard !blocks.isEmpty else { return }

        let inserts = blocks.map { block in
            [
                "vision_group_id": visionGroupId.uuidString,
                "item_type": block.itemType,
                "identifiers": block.identifiers,
                "active": true
            ]
        }

        _ = try await client
            .from("vision_group_blocks")
            .insert(inserts)
            .execute()
    }

    public func fetchVisionGroupBlocks(visionGroupId: UUID) async throws -> [VisionGroupBlockRow] {
        let res = try await client
            .from("vision_group_blocks")
            .select("vision_group_id,item_type,identifiers,active")
            .eq("vision_group_id", value: visionGroupId.uuidString)
            .execute()
            
        return try JSONDecoder.tv().decode([VisionGroupBlockRow].self, from: res.data)
    }

    public func deleteVisionGroup(id: UUID) async throws {
        _ = try await client
            .from("vision_groups")
            .delete()
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func fetchVisionGroups(userId: UUID, limit: Int) async throws -> [DBVisionGroup] {
        let response = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: response.data)
    }

    public func fetchVisionGroups(userId: UUID, nameILike: String, limit: Int) async throws -> [DBVisionGroup] {
        let response = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .ilike("name", pattern: nameILike)
            .limit(limit)
            .execute()
            
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: response.data)
    }

    public func fetchVisionGroups(userId: UUID, excludingId: UUID, limit: Int) async throws -> [DBVisionGroup] {
        let response = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .neq("id", value: excludingId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: response.data)
    }

    public func insertVisionGroup(userId: UUID, name: String, emoji: String?) async throws -> DBVisionGroup {
        struct Insert: Encodable {
            let user_id: String
            let name: String
            let emoji: String?
        }
        let payload = Insert(user_id: userId.uuidString, name: name, emoji: emoji)
        let response = try await client
            .from("vision_groups")
            .insert(payload)
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBVisionGroup.self, from: response.data)
    }

    public func updateVisionGroup(id: UUID, name: String, emoji: String?) async throws -> DBVisionGroup {
        struct Update: Encodable {
            let name: String
            let emoji: String?
        }
        let payload = Update(name: name, emoji: emoji)
        let response = try await client
            .from("vision_groups")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBVisionGroup.self, from: response.data)
    }

    // MARK: - Vision Captures
    public func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCaptureRow? {
        let response = try await client
            .from("vision_captures")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: visionGroupId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .execute()
            
        let rows = try JSONDecoder.tv().decode([VisionCaptureRow].self, from: response.data)
        return rows.first
    }

    public func upsertVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCaptureRow {
        let payload = [
            "user_id": userId.uuidString.lowercased(),
            "vision_group_id": visionGroupId.uuidString.lowercased(),
            "day_key": dayKey
        ]
        let response = try await client
            .from("vision_captures")
            .upsert(payload, onConflict: "user_id,vision_group_id,day_key")
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(VisionCaptureRow.self, from: response.data)
    }

    public func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCaptureRow] {
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("vision_captures")
            .select()
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([VisionCaptureRow].self, from: response.data)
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

    public func fetchPendingFriendRequests(userId: UUID) async throws -> [DBFriend] {
        let response = try await client
            .from("friends")
            .select()
            .eq("addressee_id", value: userId.uuidString.lowercased())
            .eq("status", value: "pending")
            .execute()
            
        return try JSONDecoder.tv().decode([DBFriend].self, from: response.data)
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

    public func fetchHabitsPartial(targetUserId: UUID) async throws -> [HabitPartialRow] {
        let response = try await client
            .from("habits")
            .select("id,vision_group_id")
            .eq("user_id", value: targetUserId.uuidString)
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitPartialRow].self, from: response.data)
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

    // MARK: - Misc
    public func hasIncompleteHabits(visionId: UUID, targetUserId: UUID) async throws -> Bool {
        struct IncompleteParams: Encodable { let vision_uuid: String; let user_uuid: String }
        let res = try await client
            .rpc("vision_has_incomplete_today", params: IncompleteParams(vision_uuid: visionId.uuidString, user_uuid: targetUserId.uuidString))
            .execute()
        
        if let obj = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]],
           let first = obj.first,
           let val = first.values.first as? Bool {
            return val
        }
        return true
    }

    public func fetchLeaderboardProfiles(userIds: [UUID]) async throws -> [LeaderboardProfileRow] {
        let response = try await client
            .from("user_profiles")
            .select("id, username, profile_image_url, stats, is_premium")
            .in("id", values: userIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([LeaderboardProfileRow].self, from: response.data)
    }

    public func createReport(reporterId: UUID, reportedUserId: UUID, reason: String, details: String?) async throws {
        struct ReportInsert: Encodable {
            let reporter_id: String
            let reported_user_id: String
            let reason: String
            let details: String?
        }
        let payload = ReportInsert(
            reporter_id: reporterId.uuidString.lowercased(),
            reported_user_id: reportedUserId.uuidString.lowercased(),
            reason: reason,
            details: details
        )
        _ = try await client
            .from("user_reports")
            .insert(payload)
            .execute()
    }

    public func fetchHabitTrackGoals(habitIds: [UUID]) async throws -> [HabitTrackGoalRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habit_track_goal")
            .select("habit_id,goal_value")
            .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitTrackGoalRow].self, from: response.data)
    }

    public func fetchHabitTimers(habitIds: [UUID]) async throws -> [HabitTimerRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habit_timer")
            .select("habit_id,duration_seconds")
            .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitTimerRow].self, from: response.data)
    }

    public func fetchHabitSchedules(habitIds: [UUID]) async throws -> [HabitScheduleRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habit_schedule")
            .select("habit_id,from_time,to_time")
            .in("habit_id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitScheduleRow].self, from: response.data)
    }

    public func fetchHabitVisionGroups(userId: UUID) async throws -> [HabitVisionGroupRow] {
        let response = try await client
            .from("habits")
            .select("id,vision_group_id")
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
        return try JSONDecoder.tv().decode([HabitVisionGroupRow].self, from: response.data)
    }

    public func fetchHabitVisionGroups(habitIds: [UUID]) async throws -> [HabitVisionGroupRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habits")
            .select("id,vision_group_id")
            .in("id", values: habitIds.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([HabitVisionGroupRow].self, from: response.data)
    }

    public func fetchHabitBlockConfigs(habitId: UUID, active: Bool) async throws -> [HabitBlockConfigRow] {
        let response = try await client
            .from("habit_block_config") // Assuming table name is habit_block_config
            .select("habit_id,item_type,identifiers,active")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("active", value: active) // Add active filter
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitBlockConfigRow].self, from: response.data)
    }

    public func deleteHabitBlockConfigs(for habitId: UUID) async throws {
        _ = try await client
            .from("habit_block_config")
            .delete()
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
    }

    public func insertHabitBlockConfigs(rows: [HabitBlockConfigRow]) async throws {
        guard !rows.isEmpty else { return }
        let inserts = rows.map { row in
            [
                "habit_id": row.habit_id.uuidString.lowercased(),
                "item_type": row.item_type,
                "identifiers": row.identifiers,
                "active": row.active
            ]
        }
        _ = try await client
            .from("habit_block_config")
            .insert(inserts)
            .execute()
    }

    public func fetchHabitBlockingReconciliationRows(
        userId: UUID,
        todayKey: String
    ) async throws -> [HabitBlockingReconciliationRow] {
        let response = try await client
            .from("habit_occurrences")
            .select("""
                habit_id,start_at,day_key,
                habits!inner(title,emoji,habit_type,habit_timer(duration_seconds)),
                habit_progress(completed,is_skipped)
            """)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .eq("habits.habit_type", value: "timer")
            .eq("day_key", value: todayKey)
            .not("start_at", operator: .is, value: "null")
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitBlockingReconciliationRow].self, from: response.data)
    }

    public func fetchHabitOccurrencesForReconciliation(
        userId: UUID,
        todayKey: String
    ) async throws -> [HabitBlockingReconciliationRow] {
        let response = try await client
            .from("habit_occurrences")
            .select("""
                habit_id,start_at,day_key,
                habits!inner(title,emoji,habit_type,habit_timer(duration_seconds)),
                habit_progress(completed,is_skipped)
            """)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .eq("habits.habit_type", value: "timer")
            .eq("day_key", value: todayKey)
            .not("start_at", operator: .is, value: "null")
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitBlockingReconciliationRow].self, from: response.data)
    }

    public func fetchHabitFeedInProgress(
        userId: UUID,
        fromDayKey: String,
        toDayKey: String
    ) async throws -> [HabitFeedInProgressRow] {
        let response = try await client.from("habit_occurrences")
            .select("""
                habit_id,day_key,start_at,end_at,updated_at,
                habits:habits(id,user_id,title,emoji,habit_type,timezone,updated_at),
                habit_progress:habit_progress(value,unit,completed,is_skipped,completed_at,updated_at)
            """)
            .gte("day_key", value: fromDayKey).lte("day_key", value: toDayKey)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .order("day_key", ascending: true).order("start_at", ascending: true, nullsFirst: true)
            .execute()
            
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        return try decoder.decode([HabitFeedInProgressRow].self, from: response.data)
    }

    public func fetchHabitsLite(userId: UUID) async throws -> [HabitHeaderRow] {
        let response = try await client.from("habits")
            .select("id,user_id,title,emoji,habit_type,timezone")
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
            
        return try JSONDecoder.tv().decode([HabitHeaderRow].self, from: response.data)
    }

    public func upsertHabitOccurrenceLite(habitId: UUID, dayKey: String) async throws -> UUID {
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.uuidString.lowercased(), day_key: dayKey)
        
        let response = try await client.from("habit_occurrences")
            .upsert(payload, onConflict: "habit_id,day_key")
            .select("id")
            .single()
            .execute()
            
        struct Row: Decodable { let id: UUID }
        return try JSONDecoder.tv().decode(Row.self, from: response.data).id
    }

    public func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        let response = try await client.from("habit_occurrences")
            .select("id")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()
            
        struct Row: Decodable { let id: UUID }
        let rows = try JSONDecoder.tv().decode([Row].self, from: response.data)
        return rows.first?.id
    }

    public func fetchHabitSettings(id: UUID) async throws -> HabitSettingsRow {
        let response = try await client.from("habits")
            .select("id,timezone,habit_type")
            .eq("id", value: id.uuidString.lowercased())
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(HabitSettingsRow.self, from: response.data)
    }

    public func updateHabitOccurrenceEndAt(id: UUID, endAt: String) async throws {
        _ = try await client.from("habit_occurrences")
            .update(["end_at": endAt])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func callStartCAS(
        habitId: UUID,
        dayKey: String,
        startAt: String,
        ifMatch: Date
    ) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_start_at: String
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.uuidString.lowercased(),
            p_day_key: dayKey,
            p_start_at: startAt,
            p_if_match: HabitDateFormatter.iso8601.string(from: ifMatch)
        )
        let res = try await client.rpc("start_habit_occurrence_cas", params: params).execute()
        return parseRpcResult(res.data)
    }

    public func callProgressCAS(
        habitId: UUID,
        dayKey: String,
        value: Double,
        unit: String,
        completed: Bool,
        ifMatch: Date
    ) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_value: Double
            let p_unit: String
            let p_completed: Bool
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.uuidString.lowercased(),
            p_day_key: dayKey,
            p_value: value,
            p_unit: unit,
            p_completed: completed,
            p_if_match: HabitDateFormatter.iso8601.string(from: ifMatch)
        )
        let res = try await client.rpc("upsert_habit_progress_cas", params: params).execute()
        return parseRpcResult(res.data)
    }

    public func callUncompleteCAS(
        habitId: UUID,
        dayKey: String,
        ifMatch: Date
    ) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.uuidString.lowercased(),
            p_day_key: dayKey,
            p_if_match: HabitDateFormatter.iso8601.string(from: ifMatch)
        )
        let res = try await client.rpc("uncomplete_habit_cas", params: params).execute()
        return parseRpcResult(res.data)
    }

    public func updateHabitProgress(id: UUID, payload: HabitProgressUpdatePayload) async throws {
        _ = try await client.from("habit_progress")
            .update(payload) // Payload is already Encodable
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func insertHabitProgress(
        occurrenceId: UUID,
        value: Double,
        unit: String,
        completed: Bool,
        isSkipped: Bool,
        completedAt: String?
    ) async throws {
        struct Insert: Encodable {
            let occurrence_id: String
            let value: Double
            let unit: String
            let completed: Bool
            let is_skipped: Bool
            let completed_at: String?
        }
        let payload = Insert(
            occurrence_id: occurrenceId.uuidString.lowercased(),
            value: value,
            unit: unit,
            completed: completed,
            is_skipped: isSkipped,
            completed_at: completedAt
        )
        _ = try await client.from("habit_progress").insert(payload).execute()
    }

    public func fetchHabitTrackGoal(habitId: UUID) async throws -> HabitTrackGoalRow? {
        let response = try await client.from("habit_track_goal")
            .select("habit_id,goal_value")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        let decoder = JSONDecoder.tv()
        let rows = try decoder.decode([HabitTrackGoalRow].self, from: response.data)
        return rows.first
    }

    public func fetchHabitSchedule(habitId: UUID) async throws -> HabitScheduleRow? {
        let response = try await client.from("habit_schedule")
            .select("habit_id,from_time,to_time")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        let decoder = JSONDecoder.tv()
        let rows = try decoder.decode([HabitScheduleRow].self, from: response.data)
        return rows.first
    }

    public func fetchHabitReminder(habitId: UUID) async throws -> HabitReminderRow? {
        let response = try await client.from("habit_reminders")
            .select("habit_id,at_time,enabled")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .limit(1)
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitReminderRow].self, from: response.data)
        return rows.first
    }

    public func fetchHabitHeader(id: UUID) async throws -> HabitHeaderRow? {
        let response = try await client.from("habits")
            .select("id,user_id,title,emoji,vision_group_id")
            .eq("id", value: id.uuidString.lowercased())
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(HabitHeaderRow.self, from: response.data)
    }

    public func fetchHabitRecurrenceFrequency(habitId: UUID) async throws -> String? {
        let response = try await client.from("habit_recurrences")
            .select("frequency")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        struct FreqRow: Decodable { let frequency: String? }
        let rows = try JSONDecoder.tv().decode([FreqRow].self, from: response.data)
        return rows.first?.frequency
    }

    public func fetchHabitCompletionsCount(habitId: UUID) async throws -> Int {
        let response = try await client
            .from("v_habits_in_progress")
            .select("day_key", head: false, count: .exact)
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
        
        return response.count ?? 0
    }

    private func parseRpcResult(_ data: Data) -> String {
        if let str = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .init(charactersIn: "\"")) {
            return str
        }
        return "ok"
    }

    public func fetchHabitRecurrenceMeta(userId: UUID) async throws -> [HabitRecurrenceMetaRow] {
        let response = try await client
            .from("habits")
            .select("id,frequency_type,created_at")
            .eq("user_id", value: userId.uuidString)
            .execute()
        
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible // Ensure consistent date decoding
        return try decoder.decode([HabitRecurrenceMetaRow].self, from: response.data)
    }

    public func fetchHabitRecurrenceDays(habitIds: [UUID]) async throws -> [HabitRecurrenceDayRow] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client
            .from("habit_recurrence_days")
            .select("habit_id,dow")
            .in("habit_id", values: habitIds.map { $0.uuidString })
            .execute()
        
        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible // Ensure consistent date decoding
        return try decoder.decode([HabitRecurrenceDayRow].self, from: response.data)
    }

    public func fetchAllCompletedHabits(userId: UUID) async throws -> [HabitCompletionRow] {
        let response = try await client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
            
        return try JSONDecoder.tv().decode([HabitCompletionRow].self, from: response.data)
    }

    public func fetchVisionGroups(userId: UUID, orderDescending: Bool) async throws -> [DBVisionGroup] {
        let response = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: !orderDescending)
            .execute()
            
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: response.data)
    }

    public func fetchPublicHabits(userId: UUID) async throws -> [PublicHabitRow] {
        let response = try await client
            .from("habits")
            .select("id,user_id,title,emoji,habit_type,frequency_type,vision_group_id,visibility")
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
            
        return try JSONDecoder.tv().decode([PublicHabitRow].self, from: response.data)
    }

    public func fetchHabitSchedules(habitIds: [String]) async throws -> [DBHabitSchedule] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_schedule").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitSchedule].self, from: response.data)
    }

    public func fetchHabitTimers(habitIds: [String]) async throws -> [DBHabitTimer] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_timer").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitTimer].self, from: response.data)
    }

    public func fetchHabitTrackGoals(habitIds: [String]) async throws -> [DBHabitTrackGoal] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_track_goal").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitTrackGoal].self, from: response.data)
    }

    public func fetchHabitRecurrences(habitIds: [String]) async throws -> [DBHabitRecurrence] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_recurrences").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitRecurrence].self, from: response.data)
    }

    public func fetchHabitRecurrenceDays(habitIds: [String]) async throws -> [DBHabitRecurrenceDay] {
        guard !habitIds.isEmpty else { return [] }
        let response = try await client.from("habit_recurrence_days").select().in("habit_id", values: habitIds).execute()
        return try JSONDecoder.tv().decode([DBHabitRecurrenceDay].self, from: response.data)
    }

    public func fetchHabit(id: UUID) async throws -> HabitRow? {
        let response = try await client.from("habits")
            .select("id,user_id,title,emoji,habit_type,timezone,vision_group_id")
            .eq("id", value: id.uuidString.lowercased())
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitRow].self, from: response.data)
        return rows.first
    }

    public func fetchDBHabit(id: UUID) async throws -> DBHabit? {
        let response = try await client.from("habits")
            .select()
            .eq("id", value: id.uuidString.lowercased())
            .execute()
        let rows = try JSONDecoder.tv().decode([DBHabit].self, from: response.data)
        return rows.first
    }

    public func insertHabit(payload: [String: AnyCodable]) async throws -> DBHabit {
        let response = try await client
            .from("habits")
            .insert(payload)
            .select()
            .single()
            .execute()
        return try JSONDecoder.tv().decode(DBHabit.self, from: response.data)
    }

    public func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws -> DBHabit {
        let response = try await client
            .from("habits")
            .update(payload)
            .eq("id", value: id.uuidString.lowercased())
            .select()
            .single()
            .execute()
        return try JSONDecoder.tv().decode(DBHabit.self, from: response.data)
    }

    public func deleteHabit(id: UUID) async throws {
        let habitIdStr = id.uuidString.lowercased()
        // Delete child tables in order (most dependent first)
        _ = try? await client.from("habit_occurrences").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_recurrences").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_schedule").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_timer").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_track_goal").delete().eq("habit_id", value: habitIdStr).execute()
        _ = try? await client.from("habit_reminders").delete().eq("habit_id", value: habitIdStr).execute()
        
        try await client.from("habits").delete().eq("id", value: habitIdStr).execute()
    }

    public func upsertHabitSchedule(habitId: UUID, fromTime: String, toTime: String) async throws {
        struct Payload: Encodable { let habit_id: String; let from_time: String; let to_time: String }
        try await client.from("habit_schedule")
            .upsert(Payload(habit_id: habitId.uuidString.lowercased(), from_time: fromTime, to_time: toTime), onConflict: "habit_id")
            .execute()
    }

    public func upsertHabitTimer(habitId: UUID, seconds: Int) async throws {
        struct Payload: Encodable { let habit_id: String; let duration_seconds: Int }
        try await client.from("habit_timer")
            .upsert(Payload(habit_id: habitId.uuidString.lowercased(), duration_seconds: seconds), onConflict: "habit_id")
            .execute()
    }

    public func upsertHabitTrackGoal(habitId: UUID, goalValue: Int, goalUnit: String) async throws {
        struct Payload: Encodable { let habit_id: String; let goal_value: Int; let goal_unit: String }
        try await client.from("habit_track_goal")
            .upsert(Payload(habit_id: habitId.uuidString.lowercased(), goal_value: goalValue, goal_unit: goalUnit), onConflict: "habit_id")
            .execute()
    }

    public func upsertHabitRecurrence(habitId: UUID, frequency: String) async throws {
        struct Payload: Encodable { let habit_id: String; let frequency: String }
        try await client.from("habit_recurrences")
            .upsert(Payload(habit_id: habitId.uuidString.lowercased(), frequency: frequency), onConflict: "habit_id")
            .execute()
    }

    public func replaceHabitRecurrenceDays(habitId: UUID, dows: [Int16]) async throws {
        let habitIdStr = habitId.uuidString.lowercased()
        _ = try await client.from("habit_recurrence_days").delete().eq("habit_id", value: habitIdStr).execute()
        guard !dows.isEmpty else { return }
        struct Day: Encodable { let habit_id: String; let dow: Int16 }
        let rows = dows.map { Day(habit_id: habitIdStr, dow: $0) }
        try await client.from("habit_recurrence_days").insert(rows).execute()
    }

    public func upsertHabitReminder(habitId: UUID, atTime: String, enabled: Bool) async throws {
        let habitIdStr = habitId.uuidString.lowercased()
        struct Payload: Encodable { let habit_id: String; let at_time: String; let enabled: Bool }
        try await client.from("habit_reminders")
            .upsert(Payload(habit_id: habitIdStr, at_time: atTime, enabled: enabled), onConflict: "habit_id")
            .execute()
    }

    public func deleteHabitReminder(habitId: UUID) async throws {
        try await client.from("habit_reminders")
            .delete()
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
    }

    public func deleteAuxiliaryRows(habitId: UUID, type: String) async throws {
        let table: String
        switch type {
        case "timer": table = "habit_timer"
        case "schedule": table = "habit_schedule"
        case "track": table = "habit_track_goal"
        default: return
        }
        try await client.from(table).delete().eq("habit_id", value: habitId.uuidString.lowercased()).execute()
    }

    public func fetchHabitTimer(habitId: UUID) async throws -> HabitTimerRow? {
        let response = try await client.from("habit_timer")
            .select("habit_id,duration_seconds")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitTimerRow].self, from: response.data)
        return rows.first
    }

    public func fetchPercentileRank(userId: UUID) async throws -> Int? {
        let response = try await client
            .rpc("get_user_percentile", params: ["p_user_id": userId.uuidString.lowercased()])
            .execute()
        
        struct PercentileResponse: Decodable {
            let percentileRank: Int?
            enum CodingKeys: String, CodingKey {
                case percentileRank = "percentileRank"
            }
        }
        
        let result = try JSONDecoder().decode(PercentileResponse.self, from: response.data)
        return result.percentileRank
    }

    public func countHabitCompletions(habitId: UUID) async throws -> Int {
        let res = try await client
            .from("v_habits_in_progress")
            .select("day_key", head: false, count: .exact)
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
        return res.count ?? 0
    }

    public func fetchHabitRecurrence(habitId: UUID) async throws -> HabitRecurrenceRow? {
        let response = try await client.from("habit_recurrences")
            .select("habit_id,frequency")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitRecurrenceRow].self, from: response.data)
        return rows.first
    }

    public func fetchHabitRecurrenceDays(habitId: UUID) async throws -> [HabitRecurrenceDayRow] {
        let response = try await client.from("habit_recurrence_days")
            .select("habit_id,dow")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .order("dow", ascending: true)
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([HabitRecurrenceDayRow].self, from: response.data)
    }

    public func fetchHabitForMomentum(id: UUID) async throws -> DBHabit? {
        let response = try await client.from("habits")
            .select("id,user_id,created_at,frequency_type")
            .eq("id", value: id.uuidString.lowercased())
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBHabit.self, from: response.data)
    }

    public func fetchSkippedDayKeys(habitId: UUID) async throws -> [String] {
        let response = try await client.from("v_habits_in_progress")
            .select("day_key")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("is_skipped", value: true)
            .execute()
            
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { $0.day_key }
    }

    public func fetchCompletedDayKeysByHabit(habitId: UUID) async throws -> [String] {
        let response = try await client.from("v_habits_in_progress")
            .select("day_key")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
            
        struct DayKeyRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([DayKeyRow].self, from: response.data)
        return rows.map { $0.day_key }
    }

    public func fetchHabitProgressList(occurrenceId: UUID) async throws -> [DBHabitProgress] {
        let response = try await client
            .from("habit_progress")
            .select("id,occurrence_id,value,unit,completed,completed_at")
            .eq("occurrence_id", value: occurrenceId.uuidString.lowercased())
            .execute()
            
        return try JSONDecoder.tv().decode([DBHabitProgress].self, from: response.data)
    }

    public func updateHabitProgress(id: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> DBHabitProgress {
        let payload: [String: Any] = [
            "value": value,
            "unit": unit,
            "completed": completed,
            "completed_at": completedAt as Any
        ]
        
        let response = try await client
            .from("habit_progress")
            .update(payload)
            .eq("id", value: id.uuidString.lowercased())
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBHabitProgress.self, from: response.data)
    }

    public func insertHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> DBHabitProgress {
        let payload: [String: Any] = [
            "occurrence_id": occurrenceId.uuidString.lowercased(),
            "value": value,
            "unit": unit,
            "completed": completed,
            "completed_at": completedAt as Any
        ]
        
        let response = try await client
            .from("habit_progress")
            .insert(payload)
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBHabitProgress.self, from: response.data)
    }

    public func deleteHabitProgress(occurrenceId: UUID) async throws {
        _ = try await client
            .from("habit_progress")
            .delete()
            .eq("occurrence_id", value: occurrenceId.uuidString.lowercased())
            .execute()
    }

    public func fetchHabitProgressId(occurrenceId: UUID) async throws -> UUID? {
        let response = try await client
            .from("habit_progress")
            .select("id")
            .eq("occurrence_id", value: occurrenceId.uuidString.lowercased())
            .limit(1)
            .execute()
            
        let rows = try JSONDecoder.tv().decode([HabitProgressRow].self, from: response.data)
        return rows.first?.id
    }

    public func upsertHabitProgressParams(params: UpsertProgParams) async throws {
        _ = try await client.rpc("upsert_habit_progress", params: params).execute()
    }

    public func startHabitOccurrenceCAS(p_habit_id: String, p_day_key: String, p_start_at: String, p_if_match: String) async throws -> String {
        let params: [String: Any] = [
            "p_habit_id": p_habit_id,
            "p_day_key": p_day_key,
            "p_start_at": p_start_at,
            "p_if_match": p_if_match
        ]
        let res = try await client.rpc("start_habit_occurrence_cas", params: params).execute()
        return String(data: res.data, encoding: .utf8)?.trimmingCharacters(in: .init(charactersIn: "\"")) ?? "ok"
    }

    public func upsertHabitProgressCAS(p_habit_id: String, p_day_key: String, p_value: Double, p_unit: String, p_completed: Bool, p_if_match: String) async throws -> String {
        let params: [String: Any] = [
            "p_habit_id": p_habit_id,
            "p_day_key": p_day_key,
            "p_value": p_value,
            "p_unit": p_unit,
            "p_completed": p_completed,
            "p_if_match": p_if_match
        ]
        let res = try await client.rpc("upsert_habit_progress_cas", params: params).execute()
        return String(data: res.data, encoding: .utf8)?.trimmingCharacters(in: .init(charactersIn: "\"")) ?? "ok"
    }

    public func uncompleteHabitCAS(p_habit_id: String, p_day_key: String, p_if_match: String) async throws -> String {
        let params: [String: Any] = [
            "p_habit_id": p_habit_id,
            "p_day_key": p_day_key,
            "p_if_match": p_if_match
        ]
        let res = try await client.rpc("uncomplete_habit_cas", params: params).execute()
        return String(data: res.data, encoding: .utf8)?.trimmingCharacters(in: .init(charactersIn: "\"")) ?? "ok"
    }

    public func clearHabitOccurrence(id: UUID) async throws {
        _ = try await client.from("habit_occurrences")
            .update(["start_at": AnyJSON.null, "end_at": AnyJSON.null])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func updateHabitProgressExtended(id: UUID, value: Double?, unit: String?, completed: Bool?, isSkipped: Bool?, completedAt: String?) async throws {
        var payload: [String: Any] = [:]
        if let value = value { payload["value"] = value }
        if let unit = unit { payload["unit"] = unit }
        if let completed = completed { payload["completed"] = completed }
        if let isSkipped = isSkipped { payload["is_skipped"] = isSkipped }
        payload["completed_at"] = completedAt as Any
        
        _ = try await client.from("habit_progress")
            .update(payload)
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func insertHabitProgressExtended(occurrenceId: UUID, value: Double, unit: String, completed: Bool, isSkipped: Bool, completedAt: String?) async throws {
        let payload: [String: Any] = [
            "occurrence_id": occurrenceId.uuidString.lowercased(),
            "value": value,
            "unit": unit,
            "completed": completed,
            "is_skipped": isSkipped,
            "completed_at": completedAt as Any
        ]
        _ = try await client.from("habit_progress").insert(payload).execute()
    }

    public func updateHabitOccurrenceEndAt(id: UUID, endAt: String) async throws {
        _ = try await client.from("habit_occurrences")
            .update(["end_at": endAt])
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func fetchUserStats(userId: UUID) async throws -> UserStatsRow? {
        let response = try await client
            .from("user_profiles")
            .select("stats")
            .eq("id", value: userId.uuidString.lowercased())
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(UserStatsRow.self, from: response.data)
    }

    public func queryInProgressRows(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [OccurrenceRow] {
        let res = try await client.from("habit_occurrences")
            .select("""
                habit_id,day_key,start_at,end_at,updated_at,
                habits:habits(id,user_id,title,emoji,habit_type,timezone,updated_at),
                habit_progress:habit_progress(value,unit,completed,is_skipped,completed_at,updated_at)
            """)
            .gte("day_key", value: fromDayKey).lte("day_key", value: toDayKey)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .order("day_key", ascending: true).order("start_at", ascending: true, nullsFirst: true)
            .execute()
        let dec = JSONDecoder.tv(); dec.dateDecodingStrategy = .tv_iso8601Compatible
        return try dec.decode([OccurrenceRow].self, from: res.data)
    }

    public func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID {
        let normalizedKey = DayKeyUtils.sanitize(dayKey)
        if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.uuidString, day_key: normalizedKey)
        do {
            let res = try await client.from("habit_occurrences")
                .upsert(payload, onConflict: "habit_id,day_key").select("id").single().execute()
            struct Row: Decodable { let id: UUID }
            return try JSONDecoder.tv().decode(Row.self, from: res.data).id
        } catch {
            if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
            throw error
        }
    }

    public func fetchHabitsAsFallback(userId: UUID) async throws -> [HabitRow] {
        let res = try await client.from("habits").select("id,user_id,title,emoji,habit_type,timezone").eq("user_id", value: userId.uuidString).execute()
        return try JSONDecoder.tv().decode([HabitRow].self, from: res.data)
    }
}

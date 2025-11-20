import Foundation
import Supabase
import UIKit
import Realtime

final class CommentsService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    private var commentsSubscription: RealtimeSubscription?
    private var commentsChannelKey: String?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    struct InsertedCommentRow: Decodable {
        let id: UUID
        let post_id: UUID
        let user_id: UUID
        let comment_text: String
        let created_at: Date?
    }

    // Add a comment
    func addComment(postId: UUID, text: String, visionCaptureId: UUID? = nil) async throws -> SupabaseManager.CommentModel {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ServiceError.invalidPayload }

        let response = try await client
            .from("comments")
            .insert([
                "post_id": postId.uuidString,
                "user_id": userId.uuidString.lowercased(),
                "comment_text": trimmed,
                "vision_capture_id": visionCaptureId?.uuidString.lowercased()
            ])
            .select("id, post_id, user_id, comment_text, created_at")
            .single()
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        let row = try decoder.decode(InsertedCommentRow.self, from: response.data)
        return SupabaseManager.CommentModel(
            id: row.id,
            post_id: row.post_id,
            user_id: row.user_id,
            comment_text: row.comment_text,
            created_at: row.created_at
        )
    }

    // Fetch comments for a post (typed decode + embedded profile)
    func fetchComments(postId: UUID, visionCaptureId: UUID? = nil, limit: Int = 20) async throws -> [SupabaseManager.CommentModel] {
        try await fetchComments(postId: postId, visionCaptureId: visionCaptureId, beforeCreatedAtISO: nil, limit: limit)
    }

    /// Paged fetch supporting "before created_at" cursor. Newest → oldest ordering.
    func fetchComments(postId: UUID, visionCaptureId: UUID? = nil, beforeCreatedAtISO: String?, limit: Int = 50) async throws -> [SupabaseManager.CommentModel] {
        let results: [SupabaseManager.CommentModel]

        if let captureId = visionCaptureId {
            let captureValue = captureId.uuidString.lowercased()
            let postValue = postId.uuidString.lowercased()
            let legacyClause = "and(vision_capture_id.is.null,post_id.eq.\(postValue))"
            let filter = "vision_capture_id.eq.\(captureValue),\(legacyClause)"
            results = try await runCommentsQuery(
                postId: postId,
                configure: { $0.or(filter) },
                beforeCreatedAtISO: beforeCreatedAtISO,
                limit: limit
            )
        } else {
            results = try await runCommentsQuery(
                postId: postId,
                configure: { $0.eq("post_id", value: postId.uuidString.lowercased()) },
                beforeCreatedAtISO: beforeCreatedAtISO,
                limit: limit
            )
        }

        let sorted = results.sorted { ($0.created_at ?? .distantPast) > ($1.created_at ?? .distantPast) }
        let limited = Array(sorted.prefix(limit))

        #if DEBUG
        logPreview(limited)
        #endif

        await MainActor.run {
            limited.forEach { comment in
                AvatarStore.shared.upsert(
                    userId: comment.user_id.uuidString,
                    url: comment.profileImageUrl,
                    username: comment.username,
                    displayName: comment.displayName
                )
            }
        }
        return limited
    }

    // Count
    func countComments(postId: UUID, visionCaptureId: UUID? = nil) async throws -> Int {
        if let captureId = visionCaptureId {
            let captureValue = captureId.uuidString.lowercased()
            let postValue = postId.uuidString.lowercased()
            let legacyClause = "and(vision_capture_id.is.null,post_id.eq.\(postValue))"
            let filter = "vision_capture_id.eq.\(captureValue),\(legacyClause)"
            return try await countQuery { $0.or(filter) }
        } else {
            return try await countQuery { $0.eq("post_id", value: postId.uuidString.lowercased()) }
        }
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
    func startCommentsStream(postId: UUID, visionCaptureId: UUID? = nil, onInsert: @escaping (SupabaseManager.CommentModel) -> Void) {
        let filterClause: String
        if let captureId = visionCaptureId {
            filterClause = "vision_capture_id=eq.\(captureId.uuidString.lowercased())"
        } else {
            filterClause = "post_id=eq.\(postId.uuidString.lowercased())"
        }
        if commentsChannelKey == filterClause, commentsSubscription != nil {
            return
        }
        Task { [weak self] in
            guard let self else { return }
            await self.releaseCommentsSubscription(reason: "restart")
            let registry = SupabaseManager.shared.realtimeRegistry
            let key = RealtimeChannelKey(schema: "public", table: "comments", filter: filterClause)
            do {
                let subscription = try await registry.makeSubscription(key: key, source: "CommentsService") { channel in
                    channel.onPostgresChange(InsertAction.self, schema: "public", table: "comments", filter: filterClause) { action in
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
                }
                self.commentsSubscription = subscription
                self.commentsChannelKey = filterClause
            } catch {
                #if DEBUG
                print("❌ CommentsService startCommentsStream failed: \(error.localizedDescription)")
                #endif
            }
        }
    }

    func stopCommentsStream() {
        Task { [weak self] in
            await self?.releaseCommentsSubscription(reason: "stop")
        }
        commentsChannelKey = nil
    }

    private func releaseCommentsSubscription(reason: String) async {
        if let subscription = commentsSubscription {
            commentsSubscription = nil
            commentsChannelKey = nil
            await subscription.cancel(reason: reason)
        }
    }

    // MARK: - Private helpers
    private func runCommentsQuery(
        postId: UUID,
        configure: (PostgrestFilterBuilder) -> PostgrestFilterBuilder,
        beforeCreatedAtISO: String?,
        limit: Int
    ) async throws -> [SupabaseManager.CommentModel] {
        struct CommentWithProfile: Decodable {
            let id: String
            let post_id: String
            let user_id: String
            let comment_text: String
            let created_at: String?
            let user_profiles: Profile?
            struct Profile: Decodable { let displayName: String?; let username: String?; let profile_image_url: String? }
        }

        var query = client
            .from("comments")
            .select("""
                id, post_id, user_id, comment_text, created_at,
                user_profiles!inner(displayName, username, profile_image_url)
            """)
        query = configure(query)
        if let before = beforeCreatedAtISO {
            query = query.lt("created_at", value: before)
        }
        let response = try await query
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        let decoder = JSONDecoder.tv()
        let arr = try decoder.decode([CommentWithProfile].self, from: response.data)
        #if DEBUG
        arr.prefix(3).forEach { row in
            print("   • row id=\(row.id) post=\(row.post_id) created=\(row.created_at ?? "nil") user=\(row.user_id)")
        }
        #endif
        let iso = ISO8601DateFormatter()
        return arr.compactMap { c in
            guard let cid = UUID(uuidString: c.id),
                  let pid = UUID(uuidString: c.post_id),
                  let uid = UUID(uuidString: c.user_id) else { return nil }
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

    private func countQuery(_ configure: (PostgrestFilterBuilder) -> PostgrestFilterBuilder) async throws -> Int {
        var query = client
            .from("comments")
            .select("id", head: true, count: .exact)
        query = configure(query)
        let response = try await query.execute()
        return response.count ?? 0
    }

#if DEBUG
    private func logPreview(_ comments: [SupabaseManager.CommentModel]) {
        print("📝 [CommentsService] returning \(comments.count) comments")
        comments.prefix(3).forEach { c in
            print("   • id=\(c.id?.uuidString ?? "nil") user=\(c.username ?? c.user_id.uuidString) created=\(c.created_at?.description ?? "nil") text=\(c.comment_text)")
        }
    }
#endif
}

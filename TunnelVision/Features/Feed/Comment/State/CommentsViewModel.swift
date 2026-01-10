import Foundation
import SwiftUI

@MainActor
final class CommentsViewModel: ObservableObject {
    enum Source {
        case feedEntry(VisionFeedEntry)
        case postId(UUID)
        case postContext(postId: UUID, captureId: UUID?)
    }

    // Inputs
    private let source: Source

    // Services
    private let supabase: SupabaseManager = .shared
    private lazy var commentsService = CommentsService(
        socialRepository: supabase.repositoryRegistry.socialRepository,
        getCurrentUserId: { self.supabase.currentUser?.id }
    )
    private lazy var postsService = PostsService(
        socialRepository: supabase.repositoryRegistry.socialRepository,
        realtimeRegistry: supabase.realtimeRegistry,
        getCurrentUser: { self.supabase.currentUser.flatMap { ($0.id, $0.id) } }
    )
    private lazy var friendsService = FriendsService(
        socialRepository: supabase.repositoryRegistry.socialRepository,
        profileRepository: supabase.repositoryRegistry.profileRepository,
        getCurrentUserId: { self.supabase.currentUser?.id }
    )

    // Header
    @Published var postHeader: VisionFeedEntry?
    @Published var minimalShareURLs: (back: URL?, front: URL?)

    // Likes
    @Published var likes: [SupabaseManager.UserSearchResult] = []
    @Published var likeCount: Int = 0
    @Published var isLikedByMe: Bool = false

    // Comments
    @Published var comments: [SupabaseManager.CommentModel] = [] // newest → oldest
    @Published var isLoading: Bool = false
    @Published var canLoadMore: Bool = true
    private var cursorCreatedAt: Date? // oldest loaded created_at (for pagination)

    // Mentions
    @Published var mentionQuery: String = ""
    @Published var mentionResults: [SupabaseManager.UserSearchResult] = []

    // Errors
    @Published var errorMessage: String?

    // Internal
    private var postId: UUID?
    private var visionCaptureId: UUID?
    private var realtimeToken = UUID()
    private var knownCommentIds: Set<UUID> = []
    private var didHydrateHeader = false

    init(source: Source) {
        self.source = source
        self.minimalShareURLs = (nil, nil)
        switch source {
        case .feedEntry(let entry):
            self.postHeader = entry
            self.postId = entry.latestPostId
            self.visionCaptureId = entry.captureId
        case .postId(let pid):
            self.postHeader = nil
            self.postId = pid
            self.visionCaptureId = nil
        case .postContext(let pid, let capture):
            self.postHeader = nil
            self.postId = pid
            self.visionCaptureId = capture
        }
    }

    func onAppear() {
        Task { await self.bootstrap() }
    }

    func refresh() {
        Task {
            self.cursorCreatedAt = nil
            self.canLoadMore = true
            await self.loadInitial()
        }
    }
    
    func onDisappear() {
        stopRealtimeStreams(reason: "view-disappear")
    }

    private func bootstrap() async {
#if DEBUG
        print("[CommentsViewModel] bootstrap source=\(sourceDescription()) postId=\(postId?.uuidString ?? "nil") captureId=\(visionCaptureId?.uuidString ?? "nil")")
#endif
        switch source {
        case .postId(let pid), .postContext(let pid, _):
            await loadHeader(for: pid)
        default:
            break
        }
        await hydrateHeaderIfNeeded()
        await loadInitial()
        await startRealtime()
    }

    private func loadHeader(for pid: UUID) async {
        do {
            // Fetch minimal post info to build a lightweight VisionFeedEntry for the header
            let row = try await supabase.repositoryRegistry.socialRepository.fetchPost(id: pid)
            
            let userUUID = row.user_id
            let userIdStr = userUUID.uuidString
            let visionIdStr = row.vision_id.uuidString
            let createdAt = row.created_at ?? .now
            
            let backURL = row.image_url_back
            let frontURL = row.image_url_front
            let captureId = row.vision_capture_id
            
            self.visionCaptureId = captureId
            self.minimalShareURLs = (URL(string: backURL), frontURL.flatMap { URL(string: $0) })

            // User profile (fallback to current user profile if lookup fails)
            var user: VisionFeedEntry.User
            do {
                let profileRow = try await supabase.repositoryRegistry.profileRepository.fetchUserProfile(id: userUUID)
                user = VisionFeedEntry.User(
                    id: userUUID,
                    username: profileRow.username,
                    displayName: profileRow.displayName,
                    avatarURL: profileRow.profile_image_url
                )
            } catch {
#if DEBUG
                print("⚠️ [CommentsViewModel] loadHeader user lookup failed for user_id=\(userIdStr): \(error.localizedDescription)")
#endif
                let fallback = supabase.userProfile
                user = VisionFeedEntry.User(
                    id: userUUID,
                    username: fallback?.username ?? "",
                    displayName: fallback?.displayName ?? "",
                    avatarURL: fallback?.profileImageUrl
                )
            }

            // Vision / habit metadata for header – tolerate missing or restricted habits
            var visionName = "Habit"
            var visionEmoji: String? = nil
            var visionGroupId = UUID(uuidString: visionIdStr) ?? UUID()

            do {
                let rows = try await supabase.repositoryRegistry.habitRepository.fetchHabitsHeader(ids: Set([UUID(uuidString: visionIdStr)].compactMap { $0 }))
                if let v = rows.first {
                    let rawTitle = (v.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !rawTitle.isEmpty { visionName = rawTitle }
                    visionEmoji = v.emoji
                    if let gid = v.vision_group_id {
                        visionGroupId = gid
                    }
                }
            } catch {
                #if DEBUG
                print("⚠️ [CommentsViewModel] loadHeader habit lookup failed for vision_id=\(visionIdStr): \(error.localizedDescription)")
                #endif
            }

            let vision = VisionFeedEntry.Vision(
                id: UUID(uuidString: visionIdStr) ?? UUID(),
                name: visionName,
                emoji: visionEmoji
            )

            let panel = HabitPanel(
                id: pid.uuidString,
                habitId: vision.id,
                habitName: vision.name,
                backURL: backURL,
                frontURL: frontURL,
                createdAt: createdAt
            )

            let entry = VisionFeedEntry(
                id: "header-\(pid.uuidString)",
                user: user,
                vision: vision,
                visionGroupId: visionGroupId,
                dateKey: VisionFeedMapping.dateKey(from: createdAt),
                captureId: captureId,
                panels: [panel],
                hasIncomplete: false,
                boostCount: 0,
                hasBoosted: false,
                lastEventAt: createdAt,
                isLiked: false,
                likeCount: 0,
                latestPostId: pid
            )

            AvatarStore.shared.upsert(
                userId: user.id.uuidString,
                url: user.avatarURL,
                username: user.username,
                displayName: user.displayName
            )

            self.postHeader = entry
            self.postId = pid
#if DEBUG
            print("[CommentsViewModel] loadHeader success postId=\(pid) captureId=\(captureId?.uuidString ?? "nil") visionId=\(vision.id) group=\(visionGroupId)")
#endif
        } catch {
            self.errorMessage = error.localizedDescription
            #if DEBUG
            print("❌ [CommentsViewModel] loadHeader failed: \(error.localizedDescription)")
            #endif
        }
    }

    private func sourceDescription() -> String {
        switch source {
        case .feedEntry:
            return "feedEntry"
        case .postId:
            return "postId"
        case .postContext:
            return "postContext"
        }
    }

    private func hydrateHeaderIfNeeded() async {
        guard !didHydrateHeader else { return }
        guard let currentHeader = postHeader else { return }
        didHydrateHeader = true

        do {
            let updated = try await buildHydratedHeader(from: currentHeader)
            self.postHeader = updated
        } catch {
#if DEBUG
            print("⚠️ [CommentsViewModel] hydrateHeader failed: \(error.localizedDescription)")
#endif
        }
    }

    private func buildHydratedHeader(from entry: VisionFeedEntry) async throws -> VisionFeedEntry {
        let captureId = entry.captureId ?? visionCaptureId
        var resolvedGroupId = entry.visionGroupId
        var dateKey = entry.dateKey
        var panels = entry.panels
        var latestPostId = entry.latestPostId
        var vision = entry.vision

        if let captureId {
            if let capture = try await supabase.visionCaptureService.fetchCapturesByIds([captureId])[captureId] {
                resolvedGroupId = capture.vision_group_id
                dateKey = capture.day_key
                let posts = try await fetchPosts(userId: entry.user.id, captureId: capture.id)
                if !posts.isEmpty {
                    let habitMeta = try await fetchHabitHeaderMeta(for: Set(posts.map { $0.vision_id }))
                    let expandedPanels = buildPanels(
                        posts: posts,
                        habitMeta: habitMeta,
                        expectedGroup: resolvedGroupId
                    )
                    if !expandedPanels.isEmpty {
                        panels = expandedPanels
                    }
                    if let newest = posts.sorted(by: { ($0.created_at ?? .distantPast) > ($1.created_at ?? .distantPast) }).first?.id {
                        latestPostId = newest
                    }
                }
                if let group = try await fetchVisionGroupMeta(id: capture.vision_group_id) {
                    vision = VisionFeedEntry.Vision(
                        id: vision.id,
                        name: normalizedTitle(group.name, fallback: vision.name),
                        emoji: group.emoji ?? vision.emoji
                    )
                }
            } else {
                // Capture was deleted; fall back to existing entry info
                self.visionCaptureId = nil
            }
        } else if let group = try await fetchVisionGroupMeta(id: resolvedGroupId) {
            vision = VisionFeedEntry.Vision(
                id: vision.id,
                name: normalizedTitle(group.name, fallback: vision.name),
                emoji: group.emoji ?? vision.emoji
            )
        }

        return VisionFeedEntry(
            id: entry.id,
            user: entry.user,
            vision: vision,
            visionGroupId: resolvedGroupId,
            dateKey: dateKey,
            captureId: captureId,
            panels: panels,
            hasIncomplete: entry.hasIncomplete,
            boostCount: entry.boostCount,
            hasBoosted: entry.hasBoosted,
            lastEventAt: entry.lastEventAt,
            isLiked: entry.isLiked,
            likeCount: entry.likeCount,
            latestPostId: latestPostId
        )
    }

    private func fetchPosts(userId: UUID, captureId: UUID) async throws -> [SupabaseManager.PostModel] {
        let rows = try await supabase.repositoryRegistry.socialRepository.fetchPosts(userId: userId, captureId: captureId)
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

    private func fetchHabitHeaderMeta(for habitIds: Set<UUID>) async throws -> [UUID: HabitHeaderRow] {
        guard !habitIds.isEmpty else { return [:] }
        let rows = try await supabase.repositoryRegistry.habitRepository.fetchHabitsHeader(ids: habitIds)
        return rows.reduce(into: [UUID: HabitHeaderRow]()) { acc, row in acc[row.id] = row }
    }

    private func fetchVisionGroupMeta(id: UUID) async throws -> VisionGroupMetaRow? {
        try await supabase.repositoryRegistry.visionRepository.fetchVisionGroupMeta(id: id)
    }

    private func buildPanels(
        posts: [SupabaseManager.PostModel],
        habitMeta: [UUID: HabitHeaderRow],
        expectedGroup: UUID
    ) -> [HabitPanel] {
        posts.compactMap { post in
            guard let id = post.id else { return nil }
            guard let createdAt = post.created_at else { return nil }
            guard let habit = habitMeta[post.vision_id] else { return nil }
            let groupId = habit.vision_group_id ?? habit.id
            guard groupId == expectedGroup else { return nil }
            let habitName = normalizedTitle(habit.title, fallback: "Habit")
            return HabitPanel(
                id: id.uuidString,
                habitId: post.vision_id,
                habitName: habitName,
                backURL: post.image_url_back,
                frontURL: post.image_url_front,
                createdAt: createdAt
            )
        }
    }

    private func normalizedTitle(_ raw: String?, fallback: String) -> String {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? fallback : trimmed
    }

    private func loadInitial() async {
        guard let pid = postId else { return }
        isLoading = true
        defer { isLoading = false }
        knownCommentIds.removeAll()
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadLikes(pid) }
            group.addTask { await self.loadComments(pid, before: nil) }
        }
    }

    func loadMore() {
        guard let pid = postId, canLoadMore, !isLoading else { return }
        Task { await loadComments(pid, before: cursorCreatedAt) }
    }

    private func loadLikes(_ pid: UUID) async {
        do {
            let uid = supabase.currentUser?.id
            async let list = postsService.fetchPostLikers(postId: pid, visionCaptureId: visionCaptureId, limit: 200)
            let (count, liked): (Int, Bool) = try await {
                if let uid {
                    let info = try await postsService.fetchLikeInfo(postId: pid, userId: uid, visionCaptureId: visionCaptureId)
                    return (info.likeCount, info.isLikedByCurrentUser)
                }
                let info = try await postsService.fetchLikeInfo(postId: pid, userId: UUID(), visionCaptureId: visionCaptureId)
                return (info.likeCount, false)
            }()
            self.likes = try await list
            likes.forEach { liker in
                AvatarStore.shared.upsert(
                    userId: liker.id,
                    url: liker.profile_image_url,
                    username: liker.username,
                    displayName: liker.displayName
                )
            }
            self.likeCount = count
            self.isLikedByMe = liked
        } catch { }
    }

    private func loadComments(_ pid: UUID, before: Date?) async {
        do {
            isLoading = true
            defer { isLoading = false }
            let iso = before.map { ISO8601DateFormatter().string(from: $0) }
            let page = try await commentsService.fetchComments(postId: pid, visionCaptureId: visionCaptureId, beforeCreatedAtISO: iso, limit: 50)
#if DEBUG
            print("🗒️ [CommentsViewModel] fetched \(page.count) comments (before=\(String(describing: before))) capture=\(String(describing: visionCaptureId))")
            page.prefix(3).forEach { cm in
                print("   • id=\(cm.id?.uuidString ?? "nil") user=\(cm.username ?? cm.user_id.uuidString) created=\(cm.created_at?.description ?? "nil") text=\(cm.comment_text)")
            }
#endif
            if before == nil {
                comments = page
                knownCommentIds = Set(page.compactMap { $0.id })
            } else {
                for comment in page {
                    guard let id = comment.id else { continue }
                    if !knownCommentIds.contains(id) {
                        knownCommentIds.insert(id)
                        comments.append(comment)
                    }
                }
            }
            cursorCreatedAt = comments.last?.created_at
            canLoadMore = page.count == 50
#if DEBUG
            print("🗒️ [CommentsViewModel] total comments after merge=\(comments.count)")
#endif
        } catch {
            errorMessage = error.localizedDescription
#if DEBUG
            print("❌ [CommentsViewModel] loadComments failed: \(error.localizedDescription)")
#endif
        }
    }

    func send(text: String) {
        guard let pid = postId else { return }
        let filtered = profanityFilter(text)
        Task { [weak self] in
            guard let self else { return }
            do {
                let inserted = try await self.commentsService.addComment(postId: pid, text: filtered, visionCaptureId: self.visionCaptureId)
                await MainActor.run {
                    let enriched = self.enrichedComment(inserted)
                    self.insertComment(enriched, atBeginning: true)
                }
            } catch {
                await MainActor.run { self.errorMessage = error.localizedDescription }
            }
        }
    }

    func delete(commentId: UUID) {
        guard let uid = supabase.currentUser?.id else { return }
        Task {
            do { try await commentsService.deleteComment(commentId: commentId, userId: uid) } catch { self.errorMessage = error.localizedDescription }
        }
    }

    func searchMentions(query: String) {
        Task {
            do { self.mentionResults = try await friendsService.searchUsers(query: query) } catch { self.mentionResults = [] }
        }
    }

    private func startRealtime() async {
        guard let pid = postId else { return }
        stopRealtimeStreams(reason: "restart")
        let token = UUID()
        realtimeToken = token
        commentsService.startCommentsStream(postId: pid, visionCaptureId: visionCaptureId) { [weak self] (cm: SupabaseManager.CommentModel) in
            Task { @MainActor in
                guard let self, self.realtimeToken == token else { return }
                let enriched = self.enrichedComment(cm)
                self.insertComment(enriched, atBeginning: true)
            }
        }
        postsService.startLikesStream(postId: pid) { [weak self] in
            Task { @MainActor in
                guard let self, self.realtimeToken == token else { return }
                await self.loadLikes(pid)
            }
        }
    }

    private func profanityFilter(_ text: String) -> String {
        let banned = ["fuck","shit","bitch"]
        var result = text
        for w in banned { result = result.replacingOccurrences(of: w, with: "•••", options: [.caseInsensitive]) }
        return result
    }

    private func enrichedComment(_ comment: SupabaseManager.CommentModel) -> SupabaseManager.CommentModel {
        var enriched = comment
        if let user = supabase.userProfile,
           let userUUID = UUID(uuidString: user.id),
           userUUID == comment.user_id {
            let displayName = user.displayName.isEmpty ? user.username : user.displayName
            enriched.displayName = displayName
            enriched.username = user.username
            enriched.profileImageUrl = user.profileImageUrl
        } else if let record = AvatarStore.shared.record(for: comment.user_id.uuidString) {
            if enriched.displayName == nil { enriched.displayName = record.displayName }
            if enriched.username == nil { enriched.username = record.username }
            if enriched.profileImageUrl == nil { enriched.profileImageUrl = record.profileImageURL }
        }
        return enriched
    }

    private func insertComment(_ comment: SupabaseManager.CommentModel, atBeginning: Bool) {
        guard let id = comment.id else { return }
        if knownCommentIds.contains(id) { return }
        knownCommentIds.insert(id)
        if atBeginning {
            comments.insert(comment, at: 0)
        } else {
            comments.append(comment)
        }
    }

    private nonisolated func stopRealtimeStreams(reason: String) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.realtimeToken = UUID()
            self.commentsService.stopCommentsStream()
            self.postsService.stopLikesStream()
            #if DEBUG
            print("[CommentsViewModel] stopRealtimeStreams reason=\(reason)")
            #endif
        }
    }

    deinit {
        stopRealtimeStreams(reason: "deinit")
    }
}

#if DEBUG
extension CommentsViewModel {
    func _test_profanityFiltered(_ text: String) -> String { profanityFilter(text) }
}
#endif



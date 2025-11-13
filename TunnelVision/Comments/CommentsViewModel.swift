import Foundation
import SwiftUI

@MainActor
final class CommentsViewModel: ObservableObject {
    enum Source {
        case feedEntry(VisionFeedEntry)
        case postId(UUID)
    }

    // Inputs
    private let source: Source

    // Services
    private let supabase: SupabaseManager = .shared
    private lazy var commentsService = CommentsService(client: supabase.client, getCurrentUserId: { self.supabase.currentUser?.id })
    private lazy var postsService = PostsService(
        client: supabase.client,
        realtimeRegistry: supabase.realtimeRegistry,
        getCurrentUser: { self.supabase.currentUser.flatMap { ($0.id, $0.id) } }
    )
    private lazy var friendsService = FriendsService(client: supabase.client, getCurrentUserId: { self.supabase.currentUser?.id })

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
    private var realtimeToken = UUID()

    init(source: Source) {
        self.source = source
        self.minimalShareURLs = (nil, nil)
        switch source {
        case .feedEntry(let entry):
            self.postHeader = entry
            self.postId = entry.latestPostId
        case .postId(let pid):
            self.postHeader = nil
            self.postId = pid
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
        if case .postId(let pid) = source { await loadHeader(for: pid) }
        await loadInitial()
        await startRealtime()
    }

    private func loadHeader(for pid: UUID) async {
        do {
            // Fetch minimal post info to build a lightweight VisionFeedEntry for the header
            let res = try await supabase.client
                .from("posts")
                .select("id,user_id,vision_id,image_url_back,image_url_front,caption,created_at")
                .eq("id", value: pid.uuidString)
                .single()
                .execute()
            guard let dict = try JSONSerialization.jsonObject(with: res.data) as? [String: Any],
                  let userIdStr = dict["user_id"] as? String,
                  let visionIdStr = dict["vision_id"] as? String,
                  let createdAtStr = dict["created_at"] as? String,
                  let createdAt = ISO8601DateFormatter().date(from: createdAtStr) else { return }

            let backURL = (dict["image_url_back"] as? String) ?? ""
            let frontURL = dict["image_url_front"] as? String
            self.minimalShareURLs = (URL(string: backURL), frontURL.flatMap { URL(string: $0) })

            // user profile
            let ures = try await supabase.client
                .from("user_profiles")
                .select("id,username,displayName,profile_image_url")
                .eq("id", value: userIdStr)
                .limit(1)
                .execute()
            let userArr = try JSONSerialization.jsonObject(with: ures.data) as? [[String: Any]]
            let u = userArr?.first
            let user = VisionFeedEntry.User(
                id: UUID(uuidString: userIdStr) ?? UUID(),
                username: (u?["username"] as? String) ?? "",
                displayName: (u?["displayName"] as? String) ?? "",
                avatarURL: u?["profile_image_url"] as? String
            )

            // vision
            let vres = try await supabase.client
                .from("habits")
                .select("id,action,emoji")
                .eq("id", value: visionIdStr)
                .limit(1)
                .execute()
            let vArr = try JSONSerialization.jsonObject(with: vres.data) as? [[String: Any]]
            let v = vArr?.first
            let vision = VisionFeedEntry.Vision(
                id: UUID(uuidString: visionIdStr) ?? UUID(),
                name: ((v?["action"] as? String) ?? "").capitalized,
                emoji: v?["emoji"] as? String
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
                dateKey: VisionFeedMapping.dateKey(from: createdAt),
                panels: [panel],
                hasIncomplete: false,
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
        } catch { self.errorMessage = error.localizedDescription }
    }

    private func loadInitial() async {
        guard let pid = postId else { return }
        isLoading = true
        defer { isLoading = false }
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
            async let list = postsService.fetchPostLikers(postId: pid, limit: 200)
            let (count, liked): (Int, Bool) = try await {
                if let uid { let info = try await postsService.fetchLikeInfo(postId: pid, userId: uid); return (info.likeCount, info.isLikedByCurrentUser) }
                let info = try await postsService.fetchLikeInfo(postId: pid, userId: UUID())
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
            let page = try await commentsService.fetchComments(postId: pid, beforeCreatedAtISO: iso, limit: 50)
            if before == nil { self.comments = page } else { self.comments.append(contentsOf: page) }
            page.forEach { comment in
                AvatarStore.shared.upsert(
                    userId: comment.user_id.uuidString,
                    url: comment.profileImageUrl,
                    username: comment.username,
                    displayName: comment.displayName
                )
            }
            self.cursorCreatedAt = self.comments.last?.created_at
            self.canLoadMore = page.count == 50
        } catch { self.errorMessage = error.localizedDescription }
    }

    func send(text: String) {
        guard let pid = postId else { return }
        let filtered = profanityFilter(text)
        Task {
            do { try await commentsService.addComment(postId: pid, text: filtered) } catch { self.errorMessage = error.localizedDescription }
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
        commentsService.startCommentsStream(postId: pid) { [weak self] cm in
            Task { @MainActor in
                guard let self, self.realtimeToken == token else { return }
                self.comments.insert(cm, at: 0)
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



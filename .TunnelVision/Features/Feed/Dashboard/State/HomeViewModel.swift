import Foundation
import Combine
import SwiftUI

enum HomeSegment: Int, CaseIterable {
    case proof
    case feed

    var title: String { self == .feed ? "My Friends" : "Take Proof" }
}


#Preview("HomeViewModel State") {
    Text("Entries: 0").padding()
}

private struct MockService: VisionFeedServiceProtocol {
    func fetchFriendsVisionFeed(limit: Int, offset: Int) async throws -> [VisionFeedEntry] { return [] }
    func viewerHasActiveVisions() async -> Bool { false }
}

@MainActor
final class HomeViewModel: ObservableObject {
    @Published var segment: HomeSegment = .feed
    @Published var entries: [VisionFeedEntry] = []
    @Published var isLoading: Bool = false
    @Published var isRefreshing: Bool = false
    @Published var hasMore: Bool = true
    @Published var showCamera: Bool = false
    @Published var hasActiveVisions: Bool = true {
        didSet {
            guard oldValue != hasActiveVisions else { return }
#if DEBUG
            print("[HomeViewModel] hasActiveVisions=\(hasActiveVisions)")
#endif
        }
    }

    private let pageSize: Int = 20
    private var offset: Int = 0

    private let feedService: VisionFeedServiceProtocol
    private let postsService: PostsService
    private let boostsService: BoostsService
    private let authStore: AuthStoreProtocol

    private var likesStreams: [String: UUID] = [:]
    private var feedReloadTask: Task<Void, Never>?

    init(
        feedService: VisionFeedServiceProtocol,
        postsService: PostsService, 
        boostsService: BoostsService,
        authStore: AuthStoreProtocol? = nil
    ) {
        self.feedService = feedService
        self.postsService = postsService
        self.boostsService = boostsService
        
        if let authStore {
            self.authStore = authStore
        } else {
            self.authStore = SupabaseManager.shared.authStore
        }
    }

    func onAppear() {
        if entries.isEmpty { Task { await refresh() } }
    }

    func refresh() async {
        await reloadFeed(force: true)
    }

    func loadMoreIfNeeded(currentId: String?) async {
        guard hasMore, !isLoading else { return }
        guard let currentId = currentId, let lastId = entries.last?.id, currentId == lastId else { return }
        isLoading = true
        defer { isLoading = false }
        offset += pageSize
        do {
            let more = try await feedService.fetchFriendsVisionFeed(limit: pageSize, offset: offset)
            if more.isEmpty { hasMore = false } else { entries += more }
        } catch { hasMore = false }
    }

    func openCamera() { showCamera = true }
    
    func reloadFeed(force: Bool = false) async {
        feedReloadTask?.cancel()
        let task = Task { [weak self] in
            guard let self else { return }
            await self.performReload(force: force)
        }
        feedReloadTask = task
        await task.value
        feedReloadTask = nil
    }

    // MARK: - Interactions
    func boost(entry: VisionFeedEntry) async {
        guard !entry.hasBoosted else { return }
        let boosterName = authStore.userProfile.map { $0.displayName.trimmingCharacters(in: .whitespacesAndNewlines) }
        let fallbackName = authStore.userProfile.map { $0.username.trimmingCharacters(in: .whitespacesAndNewlines) }
        let displayName = (boosterName?.isEmpty == false ? boosterName : fallbackName) ?? "A friend"
        do {
            let total = try await boostsService.tapBoost(
                visionGroupId: entry.visionGroupId,
                targetUserId: entry.user.id,
                visionName: entry.vision.name,
                boosterDisplayName: displayName,
                fallbackHabitId: entry.vision.id,
                visionCaptureId: entry.captureId
            )
            await MainActor.run {
                if let idx = entries.firstIndex(where: { $0.id == entry.id }) {
                    entries[idx].hasBoosted = true
                    entries[idx].boostCount = total
                }
            }
        } catch {
#if DEBUG
            print("❌ [HomeViewModel] boost failed: \(error.localizedDescription)")
#endif
        }
    }

    func toggleLike(entry: VisionFeedEntry) async {
        guard let idx = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        guard let postId = entries[idx].latestPostId else { return }
        let was = entries[idx].isLiked
        entries[idx].isLiked.toggle()
        entries[idx].likeCount += was ? -1 : 1
        do {
            let captureId = entries[idx].captureId
            if was {
                try await postsService.unlikePost(postId: postId, visionCaptureId: captureId)
            } else {
                try await postsService.likePost(postId: postId, visionCaptureId: captureId)
            }
        } catch {
            entries[idx].isLiked = was
            entries[idx].likeCount += was ? 1 : -1
        }
    }

    func startLikesStream(entryId: String, postId: UUID) {
        likesStreams[entryId] = postId
        postsService.startLikesStream(postId: postId) { [weak self] in
            guard let self = self else { return }
            Task { await self.refreshLikeInfo(entryId: entryId, postId: postId) }
        }
    }

    func stopLikesStream(entryId: String) {
        likesStreams.removeValue(forKey: entryId)
        postsService.stopLikesStream()
    }

    private func refreshLikeInfo(entryId: String, postId: UUID) async {
        guard let currentUser = authStore.currentUser?.id else { return }
        do {
            let captureId = entries.first(where: { $0.id == entryId })?.captureId
            let info = try await postsService.fetchLikeInfo(postId: postId, userId: currentUser, visionCaptureId: captureId)
            if let idx = entries.firstIndex(where: { $0.id == entryId }) {
                entries[idx].likeCount = info.likeCount
                entries[idx].isLiked = info.isLikedByCurrentUser
            }
        } catch { }
    }
    
    private func performReload(force: Bool) async {
        let shouldProceed = await MainActor.run { () -> Bool in
            if !force && isRefreshing { return false }
            isRefreshing = true
            offset = 0
            return true
        }
        guard shouldProceed else { return }
        
        do {
            let newEntries = try await feedService.fetchFriendsVisionFeed(limit: pageSize, offset: 0)
            let active = await feedService.viewerHasActiveVisions()
            await MainActor.run {
                entries = newEntries
                hasMore = newEntries.count == pageSize
                hasActiveVisions = active
                isRefreshing = false
            }
        } catch {
            let active = await feedService.viewerHasActiveVisions()
            await MainActor.run {
                hasActiveVisions = active
                isRefreshing = false
            }
        }
    }
    
    // MARK: - Delete Post
    
    /// Deletes a post (panel) from the feed. Only works for owner's own posts.
    func deletePost(entry: VisionFeedEntry, panel: HabitPanel) async {
        // Verify this is the owner's post
        guard entry.user.id == authStore.currentUser?.id else { return }
        
        // Find the post ID from the panel
        guard let postId = UUID(uuidString: panel.id) else { return }
        
        // Create a PostModel to delete
        let postModel = SupabaseManager.PostModel(
            id: postId,
            user_id: entry.user.id,
            vision_id: panel.habitId,
            image_url_back: panel.backURL,
            image_url_front: panel.frontURL,
            created_at: panel.createdAt,
            vision_capture_id: entry.captureId
        )
        
        do {
            try await postsService.deletePost(post: postModel)
            
            // Update local state - remove the panel from the entry
            await MainActor.run {
                if let entryIdx = entries.firstIndex(where: { $0.id == entry.id }) {
                    var updatedEntry = entries[entryIdx]
                    updatedEntry.panels.removeAll { $0.id == panel.id }
                    
                    // If no panels left, remove the entire entry
                    if updatedEntry.panels.isEmpty {
                        entries.remove(at: entryIdx)
                    } else {
                        entries[entryIdx] = updatedEntry
                    }
                }
            }
        } catch {
            #if DEBUG
            print("❌ [HomeViewModel] deletePost failed: \(error.localizedDescription)")
            #endif
        }
    }
}

extension HomeViewModel {
    static func preview() -> HomeViewModel {
        let supabase = SupabaseManager.shared
        return HomeViewModel(
            feedService: supabase.visionFeedService,
            postsService: supabase.postsService,
            boostsService: BoostsService(
                habitRepository: supabase.repositoryRegistry.habitRepository,
                socialRepository: supabase.repositoryRegistry.socialRepository,
                sessionProvider: supabase.authStore
            )
        )
    }
}



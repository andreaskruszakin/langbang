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

    private var likesStreams: [String: UUID] = [:]

    init(feedService: VisionFeedServiceProtocol, postsService: PostsService, boostsService: BoostsService) {
        self.feedService = feedService
        self.postsService = postsService
        self.boostsService = boostsService
    }

    func onAppear() {
        if entries.isEmpty { Task { await refresh() } }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        offset = 0
        do {
            let newEntries = try await feedService.fetchFriendsVisionFeed(limit: pageSize, offset: 0)
            entries = newEntries
            hasMore = newEntries.count == pageSize
            let active = await feedService.viewerHasActiveVisions()
            hasActiveVisions = active
        } catch {
            // Keep old entries on failure
            let active = await feedService.viewerHasActiveVisions()
            hasActiveVisions = active
        }
        isRefreshing = false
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

    // MARK: - Interactions
    func boost(entry: VisionFeedEntry) async {
        do { try await boostsService.tapBoost(visionId: entry.vision.id, targetUserId: entry.user.id) } catch { }
    }

    func toggleLike(postId: UUID, for entryId: String) async {
        guard let idx = entries.firstIndex(where: { $0.id == entryId }) else { return }
        let was = entries[idx].isLiked
        entries[idx].isLiked.toggle()
        entries[idx].likeCount += was ? -1 : 1
        do {
            if was { try await postsService.unlikePost(postId: postId) }
            else { try await postsService.likePost(postId: postId) }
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
        guard let currentUser = SupabaseManager.shared.currentUser?.id else { return }
        do {
            let info = try await postsService.fetchLikeInfo(postId: postId, userId: currentUser)
            if let idx = entries.firstIndex(where: { $0.id == entryId }) {
                entries[idx].likeCount = info.likeCount
                entries[idx].isLiked = info.isLikedByCurrentUser
            }
        } catch { }
    }
}



import Foundation
import SwiftUI

// ViewModel powering the Activity (Notifications) screen.
@MainActor
final class ActivityViewModel: ObservableObject {
    // MARK: - Nested Types
    struct Actor: Identifiable, Hashable {
        let id: String
        let username: String
        let displayName: String
        let profileImageUrl: String?
    }

    struct ActivityItem: Identifiable, Hashable {
        enum Kind: Hashable {
            case like(count: Int, actors: [Actor])
            case comment(actor: Actor, text: String)
            case boost(count: Int, actors: [Actor])
        }
        let id: String
        let createdAt: Date
        let kind: Kind
        let postId: UUID?
        let visionId: UUID?
    }

    // MARK: - Published
    @Published var pendingRequestCount: Int = 0
    @Published var latestRequestCreatedAt: Date? = nil
    @Published var firstRequesterName: String? = nil

    @Published var notificationsNew: [ActivityItem] = []
    @Published var notificationsWeek: [ActivityItem] = []

    @Published var isLoading: Bool = false
    @Published var errorMessage: String? = nil

    // MARK: - Private
    private let supabase: SupabaseManager
    private let socialRepository: SocialRepositoryProtocol
    private let calendar = Calendar.current

    init(
        supabase: SupabaseManager = .shared,
        socialRepository: SocialRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.socialRepository
    ) {
        self.supabase = supabase
        self.socialRepository = socialRepository
    }

    // MARK: - Lifecycle
    func onAppear() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            seedForPreview()
            return
        }
        #endif
        refresh()
    }

    func refresh() {
        errorMessage = nil
        Task { await loadFriendRequests() }
        Task { await loadNotifications() }
    }

    // MARK: - Friend Requests
    @MainActor
    private func updateFriendRequests(pairs: [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)]) {
        pendingRequestCount = pairs.count
        latestRequestCreatedAt = pairs.first?.0.created_at
        firstRequesterName = pairs.first?.1.username
    }

    private func loadFriendRequests() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            supabase.fetchPendingFriendRequestsWithDetails { [weak self] pairs, _ in
                DispatchQueue.main.async { [weak self] in
                    if let pairs { self?.updateFriendRequests(pairs: pairs) }
                    continuation.resume()
                }
            }
        }
    }

    // MARK: - Notifications
    private func loadNotifications() async {
        guard let myId = supabase.currentUser?.id else {
            await MainActor.run {
                self.notificationsNew = []
                self.notificationsWeek = []
            }
            return
        }

        // Time windows
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now

        do {
            let (likes, comments, boosts) = try await (
                fetchRecentLikes(forOwner: myId, since: sevenDaysAgo),
                fetchRecentComments(forOwner: myId, since: sevenDaysAgo),
                fetchRecentBoosts(forOwner: myId, since: sevenDaysAgo)
            )

            // Combine and group
            let combined = likes + comments + boosts
            let sorted = combined.sorted { $0.createdAt > $1.createdAt }

            // Split windows
            let newItems = sorted.filter { $0.createdAt >= startOfToday }
            let weekItems = sorted.filter { $0.createdAt < startOfToday }

            await MainActor.run {
                self.notificationsNew = newItems
                self.notificationsWeek = weekItems
            }
        } catch {
            await MainActor.run { self.errorMessage = error.localizedDescription }
        }
    }

    // MARK: - Queries
    private func fetchRecentLikes(forOwner ownerId: UUID, since: Date) async throws -> [ActivityItem] {
        let rows = try await self.socialRepository.fetchRecentLikes(ownerId: ownerId, since: since)
        let mine = rows.filter { $0.posts.user_id == ownerId }
        
        var items: [ActivityItem] = []
        for row in mine {
            let actor = Actor(
                id: row.user_id.uuidString,
                username: row.user_profiles.username,
                displayName: row.user_profiles.displayName,
                profileImageUrl: row.user_profiles.profile_image_url
            )
            items.append(ActivityItem(
                id: UUID().uuidString,
                createdAt: row.created_at,
                kind: .like(count: 1, actors: [actor]),
                postId: row.post_id,
                visionId: nil
            ))
        }
        cacheActors(from: items)
        return items
    }

    private func fetchRecentComments(forOwner ownerId: UUID, since: Date) async throws -> [ActivityItem] {
        let rows = try await self.socialRepository.fetchRecentComments(ownerId: ownerId, since: since)
        let mine = rows.filter { $0.posts.user_id == ownerId }
        
        let items: [ActivityItem] = mine.map { row in
            let actor = Actor(
                id: row.user_id.uuidString,
                username: row.user_profiles.username,
                displayName: row.user_profiles.displayName,
                profileImageUrl: row.user_profiles.profile_image_url
            )
            return ActivityItem(
                id: UUID().uuidString,
                createdAt: row.created_at,
                kind: .comment(actor: actor, text: row.comment_text),
                postId: row.post_id,
                visionId: nil
            )
        }
        cacheActors(from: items)
        return items
    }

    private func fetchRecentBoosts(forOwner ownerId: UUID, since: Date) async throws -> [ActivityItem] {
        let rows = try await self.socialRepository.fetchRecentBoosts(ownerId: ownerId, since: since)
        
        let mapped: [(Actor, Date)] = rows.map { row in
            let actor = Actor(
                id: row.user_profiles.id.uuidString,
                username: row.user_profiles.username,
                displayName: row.user_profiles.displayName,
                profileImageUrl: row.user_profiles.profile_image_url
            )
            return (actor, row.created_at)
        }

        let grouped = Dictionary(grouping: mapped) { (pair: (Actor, Date)) -> Date in
            let comps = calendar.dateComponents([.year, .month, .day], from: pair.1)
            return calendar.date(from: comps) ?? pair.1
        }
        let items = grouped.values.map { group in
            let actors = group.prefix(3).map { $0.0 }
            let mostRecent = group.map { $0.1 }.max() ?? Date()
            return ActivityItem(id: UUID().uuidString, createdAt: mostRecent, kind: .boost(count: group.count, actors: actors), postId: nil, visionId: nil)
        }
        cacheActors(from: items)
        return items
    }

    #if DEBUG
    private func seedForPreview() {
        self.pendingRequestCount = 0
        let actor = Actor(id: UUID().uuidString, username: "pukhadavid", displayName: "David", profileImageUrl: nil)
        self.notificationsNew = [
            ActivityItem(id: "a", createdAt: Date().addingTimeInterval(-3600), kind: .like(count: 3, actors: [actor]), postId: nil, visionId: nil),
            ActivityItem(id: "b", createdAt: Date().addingTimeInterval(-7200), kind: .comment(actor: actor, text: "Nice!"), postId: nil, visionId: nil),
        ]
        self.notificationsWeek = [
            ActivityItem(id: "c", createdAt: Date().addingTimeInterval(-86400*2), kind: .boost(count: 2, actors: [actor]), postId: nil, visionId: nil)
        ]
    }
    #endif
}

private extension ActivityViewModel {
    @MainActor
    func cacheActors(from items: [ActivityItem]) {
        let actors: [Actor] = items.flatMap { item in
            switch item.kind {
            case .like(_, let group): return group
            case .comment(let actor, _): return [actor]
            case .boost(_, let group): return group
            }
        }
        actors.forEach { actor in
            AvatarStore.shared.upsert(
                userId: actor.id,
                url: actor.profileImageUrl,
                username: actor.username,
                displayName: actor.displayName
            )
        }
    }
}



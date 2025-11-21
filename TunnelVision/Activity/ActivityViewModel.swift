import Foundation
import SwiftUI

// ViewModel powering the Activity (Notifications) screen.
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
    private let calendar = Calendar.current

    init(supabase: SupabaseManager = .shared) {
        self.supabase = supabase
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
        let iso = ISO8601DateFormatter().string(from: since)
        // Likes on my posts → join likes → posts (owner) → profiles (likers)
        let res = try await supabase.client
            .rpc("recent_likes_for_owner", params: ["owner_uuid": ownerId.uuidString, "since_iso": iso])
            .execute()

        if !res.data.isEmpty {
            struct Row: Decodable { let user_id: String; let username: String; let displayName: String; let profile_image_url: String?; let created_at: Date }
            if let rows = try? JSONDecoder.tv().decode([Row].self, from: res.data) {
                // Group by day+post aggregation is overkill; just bundle by hour bucket
                let grouped = Dictionary(grouping: rows) { (row: Row) -> Date in
                    let comps = calendar.dateComponents([.year, .month, .day, .hour], from: row.created_at)
                    return calendar.date(from: comps) ?? row.created_at
                }
                let items = grouped.values.map { group in
                    let actors = group.prefix(3).map { Actor(id: $0.user_id, username: $0.username, displayName: $0.displayName, profileImageUrl: $0.profile_image_url) }
                    let mostRecent = group.map { $0.created_at }.max() ?? Date()
                    return ActivityItem(id: UUID().uuidString, createdAt: mostRecent, kind: .like(count: group.count, actors: actors), postId: nil, visionId: nil)
                }
                await cacheActors(from: items)
                return items
            }
        }

        // Fallback: query without RPC if missing
        let likesRes = try await supabase.client
            .from("likes")
            .select("user_id, created_at, post_id, posts!inner(user_id), user_profiles!inner(username,displayName,profile_image_url)")
            .gte("created_at", value: iso)
            .execute()

        guard let arr = try? JSONSerialization.jsonObject(with: likesRes.data) as? [[String: Any]] else { return [] }
        let mine = arr.filter { ($0["posts"] as? [String: Any])?["user_id"] as? String == ownerId.uuidString.lowercased() }
        var items: [ActivityItem] = []
        for item in mine {
            guard let likerId = item["user_id"] as? String else {
#if DEBUG
                print("⚠️ [ActivityViewModel] skipping like row without user_id: \(item)")
#endif
                continue
            }
            let created = (item["created_at"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) } ?? Date()
            let p = (item["user_profiles"] as? [String: Any])
            let actor = Actor(
                id: likerId,
                username: (p?["username"] as? String) ?? "",
                displayName: (p?["displayName"] as? String) ?? "",
                profileImageUrl: p?["profile_image_url"] as? String
            )
            let postIdStr = item["post_id"] as? String
            items.append(ActivityItem(id: UUID().uuidString, createdAt: created, kind: .like(count: 1, actors: [actor]), postId: postIdStr.flatMap(UUID.init(uuidString:)), visionId: nil))
        }
        await cacheActors(from: items)
        return items
    }

    private func fetchRecentComments(forOwner ownerId: UUID, since: Date) async throws -> [ActivityItem] {
        let iso = ISO8601DateFormatter().string(from: since)
        let res = try await supabase.client
            .from("comments")
            .select("comment_text, created_at, user_id, post_id, posts!inner(user_id), user_profiles!inner(username,displayName,profile_image_url)")
            .gte("created_at", value: iso)
            .order("created_at", ascending: false)
            .execute()

        guard let arr = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]] else { return [] }
        let mine = arr.filter { ($0["posts"] as? [String: Any])?["user_id"] as? String == ownerId.uuidString.lowercased() }
        let items: [ActivityItem] = mine.compactMap { (row: [String: Any]) -> ActivityItem? in
            guard let actorId = row["user_id"] as? String else {
#if DEBUG
                print("⚠️ [ActivityViewModel] skipping comment row without user_id: \(row)")
#endif
                return nil
            }
            let created = (row["created_at"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) } ?? Date()
            let p = (row["user_profiles"] as? [String: Any])
            let actor = Actor(
                id: actorId,
                username: (p?["username"] as? String) ?? "",
                displayName: (p?["displayName"] as? String) ?? "",
                profileImageUrl: p?["profile_image_url"] as? String
            )
            let text = (row["comment_text"] as? String) ?? ""
            let postIdStr = row["post_id"] as? String
            return ActivityItem(id: UUID().uuidString, createdAt: created, kind: .comment(actor: actor, text: text), postId: postIdStr.flatMap(UUID.init(uuidString:)), visionId: nil)
        }
        await cacheActors(from: items)
        return items
    }

    private func fetchRecentBoosts(forOwner ownerId: UUID, since: Date) async throws -> [ActivityItem] {
        let iso = ISO8601DateFormatter().string(from: since)
        let res = try await supabase.client
            .from("boosts")
            .select("booster_id, created_at, user_id, user_profiles!inner(id,username,displayName,profile_image_url)")
            .eq("user_id", value: ownerId.uuidString)
            .gte("created_at", value: iso)
            .order("created_at", ascending: false)
            .execute()

        guard let arr = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]] else { return [] }
        // Group by day_key style bucket
        let rows: [(Actor, Date)] = arr.compactMap { row in
            let p = row["user_profiles"] as? [String: Any]
            guard let id = p?["id"] as? String else {
#if DEBUG
                print("⚠️ [ActivityViewModel] skipping boost row without user_profiles.id: \(row)")
#endif
                return nil
            }
            let created = (row["created_at"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) } ?? Date()
            let actor = Actor(
                id: id,
                username: (p?["username"] as? String) ?? "",
                displayName: (p?["displayName"] as? String) ?? "",
                profileImageUrl: p?["profile_image_url"] as? String
            )
            return (actor, created)
        }

        let grouped = Dictionary(grouping: rows) { (pair: (Actor, Date)) -> Date in
            let comps = calendar.dateComponents([.year, .month, .day], from: pair.1)
            return calendar.date(from: comps) ?? pair.1
        }
        let items = grouped.values.map { group in
            let actors = group.prefix(3).map { $0.0 }
            let mostRecent = group.map { $0.1 }.max() ?? Date()
            return ActivityItem(id: UUID().uuidString, createdAt: mostRecent, kind: .boost(count: group.count, actors: actors), postId: nil, visionId: nil)
        }
        await cacheActors(from: items)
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



import Foundation
import Supabase

// Supabase-backed implementation of LeaderboardServiceProtocol
// Computes metrics from posts for the current user and accepted friends
final class SupabaseLeaderboardService: LeaderboardServiceProtocol {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    func fetchLeaderboard(metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        guard let currentUserId = getCurrentUserId() else { throw ServiceError.notAuthenticated }

        // 1) Get accepted friends (ids)
        let friendsService = FriendsService(client: client, getCurrentUserId: getCurrentUserId)
        let friends = try await friendsService.fetchFriends()
        let friendIds: [UUID] = friends.compactMap { UUID(uuidString: $0.id) }
        let allUserIds: [UUID] = [currentUserId] + friendIds
        if allUserIds.isEmpty { return [] }

        // 2) Fetch posts, habit progress, and profiles in parallel
        let userIdStrings = allUserIds.map { $0.uuidString.lowercased() }
        
        async let postsResponseTask = client.from("posts")
            .select("user_id, vision_id, created_at")
            .in("user_id", values: userIdStrings)
            .execute()

        struct PostRow: Decodable {
            let user_id: UUID
            let vision_id: UUID
            let created_at: Date
        }
        
        // Fetch habit completions from v_habits_in_progress (same source as ProfileViewModel)
        async let habitsResponseTask = client.from("v_habits_in_progress")
            .select("user_id, day_key, completed")
            .in("user_id", values: userIdStrings)
            .eq("completed", value: true)
            .execute()
        
        struct HabitProgressRow: Decodable {
            let user_id: UUID
            let day_key: String
            let completed: Bool
        }
        
        async let profilesResponseTask = client.from("user_profiles")
            .select("id, username, profile_image_url")
            .in("id", values: userIdStrings)
            .execute()

        let (postsResponse, habitsResponse, profilesResponse) = try await (postsResponseTask, habitsResponseTask, profilesResponseTask)
        let decoder = JSONDecoder.tv()
        let postRows = try decoder.decode([PostRow].self, from: postsResponse.data)
        let habitRows = try decoder.decode([HabitProgressRow].self, from: habitsResponse.data)

        // 3) Aggregate metrics in-memory for simplicity (small friend graph)
        var proofsTakenByUser: [UUID: Int] = [:]
        var habitsDoneByUser: [UUID: Int] = [:]
        var streakDaysByUser: [UUID: Int] = [:]

        // Count proofs taken from posts
        for row in postRows {
            proofsTakenByUser[row.user_id, default: 0] += 1
        }

        // Compute streak and habitsDone from v_habits_in_progress
        // This matches ProfileViewModel.loadMetrics() logic exactly:
        // - streakDays = unique days with at least one completed habit
        // - habitsDone = total count of completed habit instances
        var completedDaysByUser: [UUID: Set<String>] = [:]
        for row in habitRows {
            completedDaysByUser[row.user_id, default: []].insert(row.day_key)
            habitsDoneByUser[row.user_id, default: 0] += 1
        }
        
        for userId in allUserIds {
            let uniqueDays = completedDaysByUser[userId] ?? []
            streakDaysByUser[userId] = uniqueDays.count
        }

        // 4) Fetch profile info (username, avatar)
        struct ProfileRow: Decodable { let id: String; let username: String; let profile_image_url: String? }
        let profiles = try decoder.decode([ProfileRow].self, from: profilesResponse.data)
        var userIdToProfile: [UUID: ProfileRow] = [:]
        for p in profiles { if let id = UUID(uuidString: p.id) { userIdToProfile[id] = p } }

        // 5) Build entries – ensure `id` is always the real user UUID (user_profiles.id/auth.users.id)
        var entries: [LeaderboardEntry] = []
        entries.reserveCapacity(allUserIds.count)
        for uid in allUserIds {
            let username = userIdToProfile[uid]?.username ?? "user"
            let avatarURL = userIdToProfile[uid]?.profile_image_url.flatMap(URL.init(string:))
            let proofs = proofsTakenByUser[uid] ?? 0
            let habits = habitsDoneByUser[uid] ?? 0
            let streak = streakDaysByUser[uid] ?? 0
            // IMPORTANT: `id` here is the canonical user/profile id used by AvatarStore & PublicProfileView
            let e = LeaderboardEntry(id: uid, username: username, avatarURL: avatarURL, streaks: streak, habitsDone: habits, proofsTaken: proofs)
            entries.append(e)
        }

        // 6) Sort and assign ranks according to requested metric
        let sorted: [LeaderboardEntry]
        switch metric {
        case .streaks: sorted = entries.sorted { $0.streaks > $1.streaks }
        case .habitsDone: sorted = entries.sorted { $0.habitsDone > $1.habitsDone }
        case .proofsTaken: sorted = entries.sorted { $0.proofsTaken > $1.proofsTaken }
        }
        await MainActor.run {
            sorted.forEach { entry in
                AvatarStore.shared.upsert(
                    userId: entry.id.uuidString,
                    url: entry.avatarURL?.absoluteString,
                    username: entry.username,
                    displayName: entry.username
                )
            }
        }
        return assignRanks(sorted)
    }

    private func assignRanks(_ entries: [LeaderboardEntry]) -> [LeaderboardEntry] {
        var ranked: [LeaderboardEntry] = []
        ranked.reserveCapacity(entries.count)
        var rank = 1
        for var e in entries { e.rank = rank; ranked.append(e); rank += 1 }
        return ranked
    }
}



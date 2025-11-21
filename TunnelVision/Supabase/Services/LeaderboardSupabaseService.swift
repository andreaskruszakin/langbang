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

        // 2) Fetch posts and profiles in parallel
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
        async let profilesResponseTask = client.from("user_profiles")
            .select("id, username, profile_image_url")
            .in("id", values: userIdStrings)
            .execute()

        let (postsResponse, profilesResponse) = try await (postsResponseTask, profilesResponseTask)
        let decoder = JSONDecoder.tv()
        let postRows = try decoder.decode([PostRow].self, from: postsResponse.data)

        // 3) Aggregate metrics in-memory for simplicity (small friend graph)
        var proofsTakenByUser: [UUID: Int] = [:]
        var habitsDoneByUser: [UUID: Int] = [:]
        var currentStreakByUser: [UUID: Int] = [:]

        // Build per-user day sets and per-user (vision, day) sets
        var daysByUser: [UUID: Set<String>] = [:]
        var visionDayPairsByUser: [UUID: Set<String>] = [:]
        let dayFormatter: DateFormatter = {
            let f = DateFormatter()
            f.calendar = Calendar(identifier: .gregorian)
            f.timeZone = TimeZone(secondsFromGMT: 0)
            f.dateFormat = "yyyy-MM-dd"
            return f
        }()

        for row in postRows {
            proofsTakenByUser[row.user_id, default: 0] += 1
            let dayKey = dayFormatter.string(from: row.created_at)
            daysByUser[row.user_id, default: []].insert(dayKey)
            let pairKey = "\(row.vision_id.uuidString)-\(dayKey)"
            visionDayPairsByUser[row.user_id, default: []].insert(pairKey)
        }

        // Compute current streak = consecutive days up to today (UTC) with at least one post
        let calendar = Calendar(identifier: .gregorian)
        let todayKey = dayFormatter.string(from: Date())
        for userId in allUserIds {
            guard var set = daysByUser[userId] else { currentStreakByUser[userId] = 0; continue }
            var streak = 0
            var date = dayFormatter.date(from: todayKey) ?? Date()
            while true {
                let key = dayFormatter.string(from: date)
                if set.contains(key) {
                    streak += 1
                    if let prev = calendar.date(byAdding: .day, value: -1, to: date) { date = prev } else { break }
                } else { break }
            }
            currentStreakByUser[userId] = streak
        }

        for (userId, pairs) in visionDayPairsByUser { habitsDoneByUser[userId] = pairs.count }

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
            let streak = currentStreakByUser[uid] ?? 0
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



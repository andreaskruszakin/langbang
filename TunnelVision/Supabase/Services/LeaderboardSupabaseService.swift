import Foundation
import Supabase

// Supabase-backed implementation of LeaderboardServiceProtocol
// Fetches login streaks and habits done for the current user and accepted friends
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

        // 2) Calculate current week bounds (Monday to Sunday)
        let (weekStart, weekEnd) = Self.currentWeekBounds()
        
        // 3) Fetch profiles (with stats for login streak) and habit completions in parallel
        let userIdStrings = allUserIds.map { $0.uuidString.lowercased() }
        
        // Fetch habit completions for habitsDone count - filtered to current week
        async let habitsResponseTask = client.from("v_habits_in_progress")
            .select("user_id, completed, day_key")
            .in("user_id", values: userIdStrings)
            .eq("completed", value: true)
            .gte("day_key", value: weekStart)
            .lte("day_key", value: weekEnd)
            .execute()
        
        // Fetch profiles with stats (contains loginStreak) and premium status
        async let profilesResponseTask = client.from("user_profiles")
            .select("id, username, profile_image_url, stats, is_premium")
            .in("id", values: userIdStrings)
            .execute()

        let (habitsResponse, profilesResponse) = try await (habitsResponseTask, profilesResponseTask)
        let decoder = JSONDecoder.tv()
        
        struct HabitProgressRow: Decodable {
            let user_id: UUID
            let completed: Bool
        }
        let habitRows = try decoder.decode([HabitProgressRow].self, from: habitsResponse.data)

        // 3) Count habits done per user
        var habitsDoneByUser: [UUID: Int] = [:]
        for row in habitRows {
            habitsDoneByUser[row.user_id, default: 0] += 1
        }

        // 4) Parse profiles with stats
        struct ProfileRow: Decodable {
            let id: String
            let username: String
            let profile_image_url: String?
            let stats: UserStats?
            let is_premium: Bool?
        }
        let profiles = try decoder.decode([ProfileRow].self, from: profilesResponse.data)
        var userIdToProfile: [UUID: ProfileRow] = [:]
        for p in profiles {
            if let id = UUID(uuidString: p.id) { userIdToProfile[id] = p }
        }

        // 5) Build entries using login streak from stats
        var entries: [LeaderboardEntry] = []
        entries.reserveCapacity(allUserIds.count)
        for uid in allUserIds {
            let profile = userIdToProfile[uid]
            let username = profile?.username ?? "user"
            let avatarURL = profile?.profile_image_url.flatMap(URL.init(string:))
            let habits = habitsDoneByUser[uid] ?? 0
            // Use login streak from stats (daily app usage streak)
            let streak = profile?.stats?.loginStreak ?? 0
            let isPremium = profile?.is_premium ?? false
            
            let e = LeaderboardEntry(id: uid, username: username, avatarURL: avatarURL, streaks: streak, habitsDone: habits, isPremium: isPremium)
            entries.append(e)
        }

        // 6) Sort and assign ranks according to requested metric
        let sorted: [LeaderboardEntry]
        switch metric {
        case .streaks: sorted = entries.sorted { $0.streaks > $1.streaks }
        case .habitsDone: sorted = entries.sorted { $0.habitsDone > $1.habitsDone }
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
    
    /// Returns the current week's Monday and Sunday as ISO date strings (yyyy-MM-dd)
    private static func currentWeekBounds() -> (start: String, end: String) {
        var cal = Calendar(identifier: .iso8601)
        cal.firstWeekday = 2 // Monday
        cal.timeZone = TimeZone(identifier: "UTC")!
        
        let today = Date()
        // Get Monday of current week
        guard let weekInterval = cal.dateInterval(of: .weekOfYear, for: today) else {
            // Fallback: return today's date for both
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withFullDate]
            let todayStr = formatter.string(from: today)
            return (todayStr, todayStr)
        }
        
        let monday = weekInterval.start
        let sunday = cal.date(byAdding: .day, value: 6, to: monday) ?? monday
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        
        return (formatter.string(from: monday), formatter.string(from: sunday))
    }
}



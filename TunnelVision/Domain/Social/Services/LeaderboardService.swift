import Foundation

/// Production implementation of LeaderboardServiceProtocol.
/// Fetches login streaks and habits done for the current user and accepted friends.
@MainActor
public final class LeaderboardService: LeaderboardServiceProtocol {
    private let friendRepository: FriendRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol

    public init(
        friendRepository: FriendRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        habitRepository: HabitRepositoryProtocol
    ) {
        self.friendRepository = friendRepository
        self.profileRepository = profileRepository
        self.habitRepository = habitRepository
    }

    public func fetchLeaderboard(for currentUserId: UUID, metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        // 1) Get accepted friends (ids)
        let friendships = try await friendRepository.fetchFriends(userId: currentUserId)
        
        #if DEBUG
        print("🏆 [Leaderboard] fetchFriends returned \(friendships.count) rows")
        #endif
        
        let friendIds: [UUID] = friendships.compactMap { fr in
            if fr.requesterId == currentUserId { return fr.addresseeId }
            if fr.addresseeId == currentUserId { return fr.requesterId }
            return nil
        }
        
        #if DEBUG
        print("🏆 [Leaderboard] Converted to \(friendIds.count) UUIDs")
        #endif
        
        let allUserIds: [UUID] = [currentUserId] + friendIds
        if allUserIds.isEmpty { return [] }

        // 2) Calculate current week bounds (Monday to Sunday)
        let (weekStart, weekEnd) = Self.currentWeekBounds()
        
        #if DEBUG
        print("🏆 [Leaderboard] Fetching profiles & habits for \(allUserIds.count) users, week=\(weekStart)-\(weekEnd)")
        #endif
        
        // 3) Fetch profiles (with stats for login streak) and habit completions in parallel
        async let habitsTask = self.habitRepository.fetchWeeklyHabitProgress(userIds: allUserIds, startKey: weekStart, endKey: weekEnd)
        async let profilesTask = self.profileRepository.fetchProfiles(ids: allUserIds)

        let (habitRows, profiles) = try await (habitsTask, profilesTask)
        
        #if DEBUG
        print("🏆 [Leaderboard] Got \(habitRows.count) habit rows, \(profiles.count) profiles")
        #endif

        // 4) Count habits done per user
        var habitsDoneByUser: [UUID: Int] = [:]
        for row in habitRows {
            habitsDoneByUser[row.userId, default: 0] += 1
        }

        var userIdToProfile: [UUID: AppUser] = [:]
        for p in profiles {
            userIdToProfile[p.id] = p
        }

        // 5) Build entries using login streak from stats
        var entries: [LeaderboardEntry] = []
        entries.reserveCapacity(allUserIds.count)
        for uid in allUserIds {
            let profile = userIdToProfile[uid]
            let username = profile?.username ?? "user"
            let avatarURL = profile?.profileImageUrl.flatMap(URL.init(string:))
            let habits = habitsDoneByUser[uid] ?? 0
            // Use login streak from stats (daily app usage streak)
            let streak = profile?.stats.loginStreak ?? 0
            let isPremium = profile?.isPremium ?? false
            
            let e = LeaderboardEntry(id: uid, username: username, avatarURL: avatarURL, streaks: streak, habitsDone: habits, isPremium: isPremium)
            entries.append(e)
        }

        #if DEBUG
        print("🏆 [Leaderboard] Built \(entries.count) entries")
        #endif
        
        // 6) Sort and assign ranks according to requested metric
        let sorted: [LeaderboardEntry]
        switch metric {
        case .streaks: sorted = entries.sorted { $0.streaks > $1.streaks }
        case .habitsDone: sorted = entries.sorted { $0.habitsDone > $1.habitsDone }
        }
        
        return assignRanks(sorted)
    }

    private func assignRanks(_ entries: [LeaderboardEntry]) -> [LeaderboardEntry] {
        var ranked: [LeaderboardEntry] = []
        ranked.reserveCapacity(entries.count)
        var rank = 1
        for var e in entries {
            e.rank = rank
            ranked.append(e)
            rank += 1
        }
        return ranked
    }
    
    /// Returns the current week's Monday and Sunday as ISO date strings (yyyy-MM-dd).
    /// Uses UTC for consistent aggregation.
    private static func currentWeekBounds() -> (start: String, end: String) {
        var cal = Calendar(identifier: .iso8601)
        cal.firstWeekday = 2 // Monday
        cal.timeZone = TimeZone(identifier: "UTC")!
        
        let today = Date()
        // Get Monday of current week
        guard let weekInterval = cal.dateInterval(of: .weekOfYear, for: today) else {
            // Fallback: return today's date for both
            let todayStr = DomainDateUtils.dayKey(for: today)
            return (todayStr, todayStr)
        }
        
        let monday = weekInterval.start
        let sunday = cal.date(byAdding: .day, value: 6, to: monday) ?? monday
        
        // Use UTC day key (timeZone set to UTC for consistent aggregation)
        return (
            DomainDateUtils.dayKey(for: monday, timeZone: cal.timeZone),
            DomainDateUtils.dayKey(for: sunday, timeZone: cal.timeZone)
        )
    }
}

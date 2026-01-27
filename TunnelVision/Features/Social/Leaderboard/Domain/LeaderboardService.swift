import Foundation

/// Protocol to allow swapping mock/real implementations
@MainActor
public protocol LeaderboardServiceProtocol: Sendable {
    func fetchLeaderboard(metric: LeaderboardMetric) async throws -> [LeaderboardEntry]
}

public enum LeaderboardServiceError: Error {
    case failed
    case notAuthenticated
}

/// Production implementation of LeaderboardServiceProtocol
/// Fetches login streaks and habits done for the current user and accepted friends
@MainActor
public final class LeaderboardService: LeaderboardServiceProtocol {
    private let friendRepository: FriendRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let avatarStore: AvatarStore

    public init(
        friendRepository: FriendRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        avatarStore: AvatarStore
    ) {
        self.friendRepository = friendRepository
        self.profileRepository = profileRepository
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.avatarStore = avatarStore
    }

    public func fetchLeaderboard(metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else {
            throw LeaderboardServiceError.notAuthenticated
        }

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
            habitsDoneByUser[row.user_id, default: 0] += 1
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
        
        await MainActor.run {
            sorted.forEach { entry in
                avatarStore.upsert(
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
        for var e in entries {
            e.rank = rank
            ranked.append(e)
            rank += 1
        }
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
            let todayStr = AppDateFormatters.iso8601DateOnly.string(from: today)
            return (todayStr, todayStr)
        }
        
        let monday = weekInterval.start
        let sunday = cal.date(byAdding: .day, value: 6, to: monday) ?? monday
        
        // Use UTC day key formatter
        return (AppDateFormatters.dayKeyUTC.string(from: monday), AppDateFormatters.dayKeyUTC.string(from: sunday))
    }
}

/// Mock implementation with static sample data
@MainActor
public final class MockLeaderboardService: LeaderboardServiceProtocol {
    private let sample: [LeaderboardEntry]

    public init() {
        self.sample = [
            .init(username: "me", avatarURL: URL(string: "https://picsum.photos/seed/me/200"), streaks: 33, habitsDone: 120),
            .init(username: "marcomargittai", avatarURL: URL(string: "https://picsum.photos/seed/a/200"), streaks: 32, habitsDone: 140),
            .init(username: "mikekacson", avatarURL: URL(string: "https://picsum.photos/seed/b/200"), streaks: 24, habitsDone: 90),
            .init(username: "imanali", avatarURL: URL(string: "https://picsum.photos/seed/c/200"), streaks: 21, habitsDone: 60)
        ]
    }

    public func fetchLeaderboard(metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        // Simulate slight latency and return sorted results
        try await Task.sleep(nanoseconds: 150_000_000)
        let sorted = sort(entries: sample, by: metric)
        return assignRanks(sorted)
    }

    private func sort(entries: [LeaderboardEntry], by metric: LeaderboardMetric) -> [LeaderboardEntry] {
        switch metric {
        case .streaks: return entries.sorted { $0.streaks > $1.streaks }
        case .habitsDone: return entries.sorted { $0.habitsDone > $1.habitsDone }
        }
    }

    private func assignRanks(_ entries: [LeaderboardEntry]) -> [LeaderboardEntry] {
        var ranked: [LeaderboardEntry] = []
        ranked.reserveCapacity(entries.count)
        var rank = 1
        for e in entries {
            var copy = e
            copy.rank = rank
            ranked.append(copy)
            rank += 1
        }
        return ranked
    }
}
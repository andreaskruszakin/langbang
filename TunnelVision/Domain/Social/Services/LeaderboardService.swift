import Foundation

/// Production implementation of LeaderboardServiceProtocol.
/// Fetches day streaks and habits done for the current user and accepted friends.
@MainActor
public final class LeaderboardService: LeaderboardServiceProtocol {
    private let friendRepository: FriendRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol
    private let nowProvider: @Sendable () -> Date

    public init(
        friendRepository: FriendRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        habitRepository: HabitRepositoryProtocol,
        nowProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.friendRepository = friendRepository
        self.profileRepository = profileRepository
        self.habitRepository = habitRepository
        self.nowProvider = nowProvider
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
        let now = nowProvider()
        let (weekStart, weekEnd) = Self.currentWeekBounds(now: now)
        
        #if DEBUG
        print("🏆 [Leaderboard] Fetching profiles & habits for \(allUserIds.count) users, week=\(weekStart)-\(weekEnd)")
        #endif
        
        // 3) Fetch profiles, weekly habit completions, and live streaks in parallel.
        async let habitsTask = self.habitRepository.fetchWeeklyHabitProgress(userIds: allUserIds, startKey: weekStart, endKey: weekEnd)
        async let profilesTask = self.profileRepository.fetchProfiles(ids: allUserIds)
        async let streaksTask = self.fetchDayStreaks(currentUserId: currentUserId, friendIds: friendIds, today: now)

        let (habitRows, profiles, streaksByUser) = try await (habitsTask, profilesTask, streaksTask)
        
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

        // 5) Build entries using fresh day streaks derived from habit completions
        var entries: [LeaderboardEntry] = []
        entries.reserveCapacity(allUserIds.count)
        for uid in allUserIds {
            let profile = userIdToProfile[uid]
            let username = profile?.username ?? "user"
            let avatarURL = profile?.profileImageUrl.flatMap(URL.init(string:))
            let habits = habitsDoneByUser[uid] ?? 0
            let streak = streaksByUser[uid] ?? 0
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
        case .streaks:
            sorted = entries.sorted { lhs, rhs in
                if lhs.streaks != rhs.streaks { return lhs.streaks > rhs.streaks }
                if lhs.habitsDone != rhs.habitsDone { return lhs.habitsDone > rhs.habitsDone }
                return lhs.username.localizedCaseInsensitiveCompare(rhs.username) == .orderedAscending
            }
        case .habitsDone:
            sorted = entries.sorted { lhs, rhs in
                if lhs.habitsDone != rhs.habitsDone { return lhs.habitsDone > rhs.habitsDone }
                if lhs.streaks != rhs.streaks { return lhs.streaks > rhs.streaks }
                return lhs.username.localizedCaseInsensitiveCompare(rhs.username) == .orderedAscending
            }
        }
        
        return assignRanks(sorted)
    }

    private func fetchDayStreaks(currentUserId: UUID, friendIds: [UUID], today: Date) async throws -> [UUID: Int] {
        let todayKey = DomainDateUtils.dayKey(for: today)
        var streaksByUser: [UUID: Int] = [:]
        streaksByUser.reserveCapacity(friendIds.count + 1)

        async let currentUserCompletionsTask = habitRepository.fetchHabitCompletions(
            userId: currentUserId,
            upToDayKey: todayKey
        )
        async let friendRowsTask: [HabitWeeklyProgress] = friendIds.isEmpty
            ? []
            : habitRepository.fetchWeeklyHabitProgress(
                userIds: friendIds,
                startKey: "1970-01-01",
                endKey: todayKey
            )

        let currentUserCompletions = try await currentUserCompletionsTask
        let friendRows = try await friendRowsTask

        streaksByUser[currentUserId] = Self.calculateStreak(
            from: Set(currentUserCompletions.map(\.dayKey)),
            asOf: today
        )

        var friendDayKeysByUser: [UUID: Set<String>] = [:]
        for row in friendRows {
            friendDayKeysByUser[row.userId, default: []].insert(row.dayKey)
        }

        for friendId in friendIds {
            streaksByUser[friendId] = Self.calculateStreak(
                from: friendDayKeysByUser[friendId] ?? [],
                asOf: today
            )
        }

        return streaksByUser
    }

    private static func calculateStreak(from dayKeys: Set<String>, asOf date: Date) -> Int {
        StreakCalculator.calculateStreak(
            from: dayKeys,
            asOf: date,
            calendar: DomainDateUtils.calendar
        )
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
    private static func currentWeekBounds(now: Date) -> (start: String, end: String) {
        var cal = Calendar(identifier: .iso8601)
        cal.firstWeekday = 2 // Monday
        cal.timeZone = TimeZone(identifier: "UTC")!

        // Get Monday of current week
        guard let weekInterval = cal.dateInterval(of: .weekOfYear, for: now) else {
            // Fallback: return today's date for both
            let todayStr = DomainDateUtils.dayKey(for: now)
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

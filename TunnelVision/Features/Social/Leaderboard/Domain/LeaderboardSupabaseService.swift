import Foundation
import Supabase

// Supabase-backed implementation of LeaderboardServiceProtocol
// Fetches login streaks and habits done for the current user and accepted friends
@MainActor
final class SupabaseLeaderboardService: LeaderboardServiceProtocol {
    private let socialRepository: SocialRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        socialRepository: SocialRepositoryProtocol? = nil,
        profileRepository: ProfileRepositoryProtocol? = nil,
        habitRepository: HabitRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil
    ) {
        let supabase = SupabaseManager.shared
        
        if let socialRepository {
            self.socialRepository = socialRepository
        } else {
            self.socialRepository = supabase.repositoryRegistry.socialRepository
        }
        
        if let profileRepository {
            self.profileRepository = profileRepository
        } else {
            self.profileRepository = supabase.repositoryRegistry.profileRepository
        }
        
        if let habitRepository {
            self.habitRepository = habitRepository
        } else {
            self.habitRepository = supabase.repositoryRegistry.habitRepository
        }
        
        if let sessionProvider {
            self.sessionProvider = sessionProvider
        } else {
            self.sessionProvider = supabase.authStore
        }
    }

    func fetchLeaderboard(metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }

        // 1) Get accepted friends (ids)
        let friendsService = FriendsService(socialRepository: socialRepository, profileRepository: profileRepository, sessionProvider: sessionProvider)
        let friends = try await friendsService.fetchFriends()
        
        #if DEBUG
        print("🏆 [Leaderboard] fetchFriends returned \(friends.count) friends")
        for f in friends {
            print("   → friend id=\(f.id) username=\(f.username)")
        }
        #endif
        
        let friendIds: [UUID] = friends.compactMap { UUID(uuidString: $0.id) }
        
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
        async let profilesTask = self.profileRepository.fetchLeaderboardProfiles(userIds: allUserIds)

        let (habitRows, profiles) = try await (habitsTask, profilesTask)
        
        #if DEBUG
        print("🏆 [Leaderboard] Got \(habitRows.count) habit rows, \(profiles.count) profiles")
        for p in profiles {
            print("   → profile id=\(p.id) username=\(p.username)")
        }
        #endif

        // 3) Count habits done per user
        var habitsDoneByUser: [UUID: Int] = [:]
        for row in habitRows {
            habitsDoneByUser[row.user_id, default: 0] += 1
        }

        var userIdToProfile: [UUID: LeaderboardProfileRow] = [:]
        for p in profiles {
            userIdToProfile[p.id] = p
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

        #if DEBUG
        print("🏆 [Leaderboard] Built \(entries.count) entries")
        for e in entries {
            print("   → entry id=\(e.id) username=\(e.username) streaks=\(e.streaks) habits=\(e.habitsDone)")
        }
        #endif
        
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
            let todayStr = AppDateFormatters.iso8601DateOnly.string(from: today)
            return (todayStr, todayStr)
        }
        
        let monday = weekInterval.start
        let sunday = cal.date(byAdding: .day, value: 6, to: monday) ?? monday
        
        // Use UTC day key formatter
        return (AppDateFormatters.dayKeyUTC.string(from: monday), AppDateFormatters.dayKeyUTC.string(from: sunday))
    }
}



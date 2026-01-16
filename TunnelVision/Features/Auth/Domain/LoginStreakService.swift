import Foundation

/// Tracks consecutive days of activity (streak).
/// Activity = opening the app OR completing at least one habit.
/// The streak continues as long as there's activity on consecutive days.
@MainActor
final class LoginStreakService {
    static let shared = LoginStreakService()
    
    public private(set) var habitRepository: HabitRepositoryProtocol?
    private var profileRepository: ProfileRepositoryProtocol?
    private var sessionProvider: AuthSessionProviding?
    
    private init() {}

    func configure(
        habitRepository: HabitRepositoryProtocol,
        profileRepository: ProfileRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitRepository = habitRepository
        self.profileRepository = profileRepository
        self.sessionProvider = sessionProvider
    }

    // MARK: - Public API
    
    /// Call this when the app opens to update the streak.
    /// The streak counts consecutive days with ANY activity (app open OR habit completion).
    /// Returns the updated streak count.
    @discardableResult
    func recordAppOpen() async throws -> Int {
        guard let sessionProvider,
              let userId = sessionProvider.getCurrentSession()?.userId else {
            throw ServiceError.notAuthenticated
        }
        
        let today = todayDateKey()
        
        // 1) Fetch current stats
        let currentStats = try await fetchCurrentStats(userId: userId)
        let lastActivityDate = currentStats.lastLoginDate
        let currentStreak = currentStats.loginStreak ?? 0
        
        // 2) If already recorded activity today, return current streak
        if lastActivityDate == today {
            return currentStreak
        }
        
        // 3) Calculate new streak by checking habit completions
        let newStreak = await calculateStreakWithHabitActivity(
            userId: userId,
            today: today,
            lastActivityDate: lastActivityDate,
            currentStreak: currentStreak
        )
        
        // 4) Update stats in database
        try await updateStats(userId: userId, currentStats: currentStats, newStreak: newStreak, today: today)
        
        #if DEBUG
        print("🔥 [LoginStreakService] Updated streak: \(currentStreak) → \(newStreak) (lastActivity: \(lastActivityDate ?? "nil") → \(today))")
        #endif
        
        return newStreak
    }
    
    /// Fetches the current streak without updating it.
    func fetchCurrentStreak() async throws -> Int {
        guard let sessionProvider,
              let userId = sessionProvider.getCurrentSession()?.userId else {
            throw ServiceError.notAuthenticated
        }
        
        let stats = try await fetchCurrentStats(userId: userId)
        return stats.loginStreak ?? 0
    }
    
    /// Recalculates streak from scratch based on habit completion history.
    /// Use this to fix incorrect streak counts.
    @discardableResult
    func recalculateStreak() async throws -> Int {
        guard let sessionProvider,
              let userId = sessionProvider.getCurrentSession()?.userId else {
            throw ServiceError.notAuthenticated
        }
        
        let today = todayDateKey()
        
        // Fetch all completion dates in the last 6 months
        let calendar = Calendar.current
        guard let sixMonthsAgo = calendar.date(byAdding: .month, value: -6, to: Date()) else {
            return 1
        }
        let fromDate = dateKeyFormatter.string(from: sixMonthsAgo)
        
        let completedDates = await fetchCompletedHabitDates(
            userId: userId,
            fromDate: fromDate,
            toDate: today
        )
        
        // Always include today (user opened app)
        var allActivityDates = completedDates
        allActivityDates.insert(today)
        
        // Calculate streak backwards from today
        var streak = 0
        var checkDate = today
        
        while allActivityDates.contains(checkDate) {
            streak += 1
            guard let previousDate = previousDateKey(before: checkDate) else {
                break
            }
            checkDate = previousDate
        }
        
        #if DEBUG
        print("🔥 [LoginStreakService] Recalculated streak: \(streak) (from \(completedDates.count) activity days)")
        #endif
        
        // Update database with corrected streak
        let currentStats = try await fetchCurrentStats(userId: userId)
        try await updateStats(userId: userId, currentStats: currentStats, newStreak: streak, today: today)
        
        return streak
    }
    
    // MARK: - Private Helpers
    
    private func fetchCurrentStats(userId: UUID) async throws -> UserStats {
        guard let profileRepository else { throw ServiceError.notAuthenticated }
        let profile = try await profileRepository.fetchProfile(id: userId)
        return profile.stats
    }
    
    private func updateStats(userId: UUID, currentStats: UserStats, newStreak: Int, today: String) async throws {
        guard let profileRepository else { throw ServiceError.notAuthenticated }
        let updatedStats = UserStats(
            activeVisions: currentStats.activeVisions,
            identities: currentStats.identities,
            dayStreak: currentStats.dayStreak,
            habitsDone: currentStats.habitsDone,
            loginStreak: newStreak,
            lastLoginDate: today
        )
        
        var profile = try await profileRepository.fetchProfile(id: userId)
        profile.stats = updatedStats
        _ = try await profileRepository.updateProfile(profile)
        
        // Update local profile cache
        await MainActor.run {
            guard let authStore = (sessionProvider as? AuthStore) else { return }
            if let profile = authStore.userProfile {
                let newProfile = UserProfile(
                    id: profile.id,
                    username: profile.username,
                    profileImageUrl: profile.profileImageUrl,
                    createdAt: profile.createdAt,
                    stats: updatedStats,
                    showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile
                )
                authStore.update(profile: newProfile)
            }
        }
    }
}

import Foundation
import Supabase

/// Tracks consecutive days of activity (streak).
/// Activity = opening the app OR completing at least one habit.
/// The streak continues as long as there's activity on consecutive days.
final class LoginStreakService {
    static let shared = LoginStreakService()
    
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    
    private init() {
        self.client = SupabaseManager.shared.client
        self.getCurrentUserId = { SupabaseManager.shared.currentUser?.id }
    }
    
    // For testing
    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }
    
    /// Call this when the app opens to update the streak.
    /// The streak counts consecutive days with ANY activity (app open OR habit completion).
    /// Returns the updated streak count.
    @discardableResult
    func recordAppOpen() async throws -> Int {
        guard let userId = getCurrentUserId() else {
            throw ServiceError.notAuthenticated
        }
        
        let today = todayDateKey()
        
        // 1) Fetch current stats
        let statsResponse = try await client
            .from("user_profiles")
            .select("stats")
            .eq("id", value: userId.uuidString.lowercased())
            .single()
            .execute()
        
        struct StatsRow: Decodable {
            let stats: UserStats?
        }
        
        let decoder = JSONDecoder.tv()
        let row = try decoder.decode(StatsRow.self, from: statsResponse.data)
        let currentStats = row.stats ?? UserStats()
        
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
        let updatedStats = UserStats(
            activeVisions: currentStats.activeVisions,
            identities: currentStats.identities,
            dayStreak: currentStats.dayStreak,
            habitsDone: currentStats.habitsDone,
            loginStreak: newStreak,
            lastLoginDate: today
        )
        
        struct UpdatePayload: Encodable {
            let stats: UserStats
        }
        
        try await client
            .from("user_profiles")
            .update(UpdatePayload(stats: updatedStats))
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
        
        #if DEBUG
        print("🔥 [LoginStreakService] Updated streak: \(currentStreak) → \(newStreak) (lastActivity: \(lastActivityDate ?? "nil") → \(today))")
        #endif
        
        // 5) Update local profile cache
        await MainActor.run {
            if let profile = SupabaseManager.shared.userProfile {
                let newProfile = UserProfile(
                    id: profile.id,
                    username: profile.username,
                    profileImageUrl: profile.profileImageUrl,
                    createdAt: profile.createdAt,
                    stats: updatedStats,
                    showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile
                )
                SupabaseManager.shared.userProfile = newProfile
            }
        }
        
        return newStreak
    }
    
    /// Calculates streak considering habit completions on "missed" app-open days.
    /// If user didn't open the app but completed a habit, the streak continues.
    private func calculateStreakWithHabitActivity(
        userId: UUID,
        today: String,
        lastActivityDate: String?,
        currentStreak: Int
    ) async -> Int {
        // If last activity was yesterday, simple increment
        if let lastDate = lastActivityDate, isYesterday(lastDate, relativeTo: today) {
            return currentStreak + 1
        }
        
        // If no last activity date, or it's today (handled above), start at 1
        guard let lastDate = lastActivityDate else {
            return 1
        }
        
        // Last activity was more than 1 day ago - check for habit completions in between
        let daysBetween = daysBetweenDates(from: lastDate, to: today)
        
        // If more than 30 days gap, don't check all - just start fresh
        if daysBetween > 30 {
            return 1
        }
        
        // Fetch all completed habit dates in the gap period
        let completedDates = await fetchCompletedHabitDates(
            userId: userId,
            fromDate: lastDate,
            toDate: today
        )
        
        #if DEBUG
        print("🔍 [LoginStreakService] Checking gap: \(lastDate) → \(today) (\(daysBetween) days)")
        print("📋 [LoginStreakService] Completed habit dates in gap: \(completedDates)")
        #endif
        
        // Check if there's continuous activity from lastActivityDate to today
        // We need habit completions for all days between lastActivityDate+1 and yesterday
        var consecutiveDays = currentStreak
        var checkDate = lastDate
        
        while true {
            guard let nextDate = nextDateKey(after: checkDate) else { break }
            
            if nextDate == today {
                // We've reached today - add 1 for today's activity (app open)
                consecutiveDays += 1
                break
            }
            
            // Check if there was a habit completion on this day
            if completedDates.contains(nextDate) {
                consecutiveDays += 1
                checkDate = nextDate
            } else {
                // Gap found - streak broken, count from first activity after gap
                #if DEBUG
                print("⚠️ [LoginStreakService] Gap found on \(nextDate) - recalculating streak")
                #endif
                return calculateStreakFromCompletions(completedDates: completedDates, today: today)
            }
        }
        
        return consecutiveDays
    }
    
    /// Calculates streak backwards from today based on completed habit dates.
    private func calculateStreakFromCompletions(completedDates: Set<String>, today: String) -> Int {
        var streak = 1 // Today counts (app open)
        var checkDate = today
        
        while let previousDate = previousDateKey(before: checkDate) {
            if completedDates.contains(previousDate) {
                streak += 1
                checkDate = previousDate
            } else {
                break
            }
        }
        
        return streak
    }
    
    /// Fetches dates where user completed at least one habit.
    private func fetchCompletedHabitDates(userId: UUID, fromDate: String, toDate: String) async -> Set<String> {
        do {
            let response = try await client
                .from("v_habits_in_progress")
                .select("day_key")
                .eq("user_id", value: userId.uuidString.lowercased())
                .eq("completed", value: true)
                .gte("day_key", value: fromDate)
                .lte("day_key", value: toDate)
                .execute()
            
            struct CompletionRow: Decodable {
                let day_key: String
            }
            
            let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: response.data)
            return Set(rows.map { $0.day_key })
        } catch {
            #if DEBUG
            print("⚠️ [LoginStreakService] Failed to fetch completed habit dates: \(error)")
            #endif
            return []
        }
    }
    
    /// Fetches the current streak without updating it.
    func fetchCurrentStreak() async throws -> Int {
        guard let userId = getCurrentUserId() else {
            throw ServiceError.notAuthenticated
        }
        
        let response = try await client
            .from("user_profiles")
            .select("stats")
            .eq("id", value: userId.uuidString.lowercased())
            .single()
            .execute()
        
        struct StatsRow: Decodable {
            let stats: UserStats?
        }
        
        let decoder = JSONDecoder.tv()
        let row = try decoder.decode(StatsRow.self, from: response.data)
        return row.stats?.loginStreak ?? 0
    }
    
    /// Recalculates streak from scratch based on habit completion history.
    /// Use this to fix incorrect streak counts.
    @discardableResult
    func recalculateStreak() async throws -> Int {
        guard let userId = getCurrentUserId() else {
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
            guard let previousDate = previousDateKey(before: checkDate) else { break }
            checkDate = previousDate
        }
        
        #if DEBUG
        print("🔥 [LoginStreakService] Recalculated streak: \(streak) (from \(completedDates.count) activity days)")
        #endif
        
        // Update database with corrected streak
        let statsResponse = try await client
            .from("user_profiles")
            .select("stats")
            .eq("id", value: userId.uuidString.lowercased())
            .single()
            .execute()
        
        struct StatsRow: Decodable {
            let stats: UserStats?
        }
        
        let decoder = JSONDecoder.tv()
        let row = try decoder.decode(StatsRow.self, from: statsResponse.data)
        let currentStats = row.stats ?? UserStats()
        
        let updatedStats = UserStats(
            activeVisions: currentStats.activeVisions,
            identities: currentStats.identities,
            dayStreak: currentStats.dayStreak,
            habitsDone: currentStats.habitsDone,
            loginStreak: streak,
            lastLoginDate: today
        )
        
        struct UpdatePayload: Encodable {
            let stats: UserStats
        }
        
        try await client
            .from("user_profiles")
            .update(UpdatePayload(stats: updatedStats))
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
        
        // Update local profile cache
        await MainActor.run {
            if let profile = SupabaseManager.shared.userProfile {
                let newProfile = UserProfile(
                    id: profile.id,
                    username: profile.username,
                    profileImageUrl: profile.profileImageUrl,
                    createdAt: profile.createdAt,
                    stats: updatedStats,
                    showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile
                )
                SupabaseManager.shared.userProfile = newProfile
            }
        }
        
        return streak
    }
    
    private var dateKeyFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f
    }
    
    // MARK: - Helpers
    
    private func todayDateKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: Date())
    }
    
    private func isYesterday(_ dateKey: String, relativeTo today: String) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        
        guard let todayDate = formatter.date(from: today),
              let lastDate = formatter.date(from: dateKey) else {
            return false
        }
        
        let calendar = Calendar.current
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: todayDate) else {
            return false
        }
        
        return calendar.isDate(lastDate, inSameDayAs: yesterday)
    }
    
    private func daysBetweenDates(from startKey: String, to endKey: String) -> Int {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        
        guard let startDate = formatter.date(from: startKey),
              let endDate = formatter.date(from: endKey) else {
            return 0
        }
        
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: startDate, to: endDate)
        return components.day ?? 0
    }
    
    private func nextDateKey(after dateKey: String) -> String? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        
        guard let date = formatter.date(from: dateKey),
              let nextDate = Calendar.current.date(byAdding: .day, value: 1, to: date) else {
            return nil
        }
        
        return formatter.string(from: nextDate)
    }
    
    private func previousDateKey(before dateKey: String) -> String? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        
        guard let date = formatter.date(from: dateKey),
              let prevDate = Calendar.current.date(byAdding: .day, value: -1, to: date) else {
            return nil
        }
        
        return formatter.string(from: prevDate)
    }
}

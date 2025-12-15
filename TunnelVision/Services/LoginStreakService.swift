import Foundation
import Supabase

/// Tracks consecutive days of app usage (login streak).
/// Each day the user opens the app counts as 1 streak day.
/// Missing a day resets the streak to 0.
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
    
    /// Call this when the app opens to update the login streak.
    /// Returns the updated streak count.
    @discardableResult
    func recordAppOpen() async throws -> Int {
        guard let userId = getCurrentUserId() else {
            throw ServiceError.notAuthenticated
        }
        
        let today = todayDateKey()
        
        // 1) Fetch current stats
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
        let currentStats = row.stats ?? UserStats()
        
        let lastLoginDate = currentStats.lastLoginDate
        let currentStreak = currentStats.loginStreak ?? 0
        
        // 2) Calculate new streak
        let newStreak: Int
        
        if lastLoginDate == today {
            // Already logged in today - no change
            return currentStreak
        } else if let lastDate = lastLoginDate, isYesterday(lastDate, relativeTo: today) {
            // Logged in yesterday - increment streak
            newStreak = currentStreak + 1
        } else {
            // Missed a day or first login - start fresh at 1
            newStreak = 1
        }
        
        // 3) Update stats in database using AnyJSON for Supabase compatibility
        let updatedStats = UserStats(
            activeVisions: currentStats.activeVisions,
            identities: currentStats.identities,
            dayStreak: currentStats.dayStreak,
            habitsDone: currentStats.habitsDone,
            loginStreak: newStreak,
            lastLoginDate: today
        )
        
        // Create update payload struct for Supabase
        struct UpdatePayload: Encodable {
            let stats: UserStats
        }
        
        try await client
            .from("user_profiles")
            .update(UpdatePayload(stats: updatedStats))
            .eq("id", value: userId.uuidString.lowercased())
            .execute()
        
        #if DEBUG
        print("🔥 [LoginStreakService] Updated streak: \(currentStreak) → \(newStreak) (lastLogin: \(lastLoginDate ?? "nil") → \(today))")
        #endif
        
        // 4) Update local profile cache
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
    
    /// Fetches the current login streak without updating it.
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
}

import Foundation

protocol AnalyticsServiceProtocol {
    /// Returns the number of consecutive days, up to and including `asOf`,
    /// during which the user has completed at least one habit. This is derived
    /// from the `v_habits_in_progress` view and mirrors the streak logic used
    /// in leaderboard/profile metrics.
    func dayStreak(for userId: UUID, asOf: Date) async throws -> Int
    func habitsDoneToday(for userId: UUID) async throws -> Int
}

final class AnalyticsService: AnalyticsServiceProtocol {
    static let shared = AnalyticsService()

    private init() {}

    func dayStreak(for userId: UUID, asOf: Date) async throws -> Int {
        let client = SupabaseManager.shared.client
        let dayKey = asOf.tv_dayKey()
        let res = try await client
            .from("v_habits_in_progress")
            .select("day_key,completed")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
            .lte("day_key", value: dayKey)
            .execute()

        struct Row: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([Row].self, from: res.data)
        let completedDays = Set(rows.map(\.day_key))

        // Walk backwards from `asOf` counting consecutive days with completions.
        var streak = 0
        var cursor = asOf.tv_midnightUTC()
        let calendar = Date.tv_calendar
        while true {
            let key = cursor.tv_dayKey()
            if completedDays.contains(key) {
                streak += 1
                guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
                cursor = prev
            } else {
                break
            }
        }
        return streak
    }

    func habitsDoneToday(for userId: UUID) async throws -> Int {
        let response = try await SupabaseManager.shared.client
            .rpc("habits_done_today", params: ["user_uuid": userId.uuidString])
            .execute()
        if let dict = try JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
           let value = dict.first?["habits_done_today"] as? Int {
            return value
        }
        return 0
    }
}



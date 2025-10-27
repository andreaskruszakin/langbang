import Foundation

protocol AnalyticsServiceProtocol {
    func dayStreak(for userId: UUID) async throws -> Int
    func habitsDoneToday(for userId: UUID) async throws -> Int
}

final class AnalyticsService: AnalyticsServiceProtocol {
    static let shared = AnalyticsService()

    private init() {}

    func dayStreak(for userId: UUID) async throws -> Int {
        let response = try await SupabaseManager.shared.client
            .rpc("get_day_streak", params: ["user_uuid": userId.uuidString])
            .execute()
        if let dict = try JSONSerialization.jsonObject(with: response.data) as? [[String: Any]],
           let value = dict.first?["day_streak"] as? Int {
            return value
        }
        return 0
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



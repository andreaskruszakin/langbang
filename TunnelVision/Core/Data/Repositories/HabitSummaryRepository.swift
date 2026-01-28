import Foundation
import Supabase

public final class HabitSummaryRepository: HabitSummaryRepositoryProtocol {
    private let client: SupabaseClient

    public init(client: SupabaseClient) {
        self.client = client
    }

    public func fetchHabitSummary(id: UUID) async throws -> HabitSummary {
        let summaries = try await fetchHabitSummaries(ids: [id])
        guard let summary = summaries.first else {
            throw NSError(
                domain: "HabitSummaryRepository",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Habit summary not found"]
            )
        }
        return summary
    }

    public func fetchHabitSummaries(userId: UUID) async throws -> [HabitSummary] {
        let rows: [HabitSummaryRow] = try await client
            .from("v_habit_summaries")
            .select()
            .eq("user_id", value: userId)
            .execute()
            .value
        return rows.map { mapSummary($0) }
    }

    public func fetchHabitSummaries(ids: [UUID]) async throws -> [HabitSummary] {
        guard !ids.isEmpty else { return [] }
        let rows: [HabitSummaryRow] = try await client
            .from("v_habit_summaries")
            .select()
            .in("id", values: ids)
            .execute()
            .value
        return rows.map { mapSummary($0) }
    }

    private func mapHabitType(_ type: PublicSchema.HabitType?) -> HabitType {
        guard let type else { return .track }
        return HabitType(rawValue: type.rawValue) ?? .track
    }

    private func parseDate(_ dateString: String?) -> Date {
        dateString?.iso8601ToDate() ?? Date()
    }

    private struct HabitSummaryRow: Decodable {
        let id: UUID
        let userId: UUID
        let habitType: PublicSchema.HabitType?
        let timezone: String?
        let createdAt: String?
        let recurrenceFrequency: PublicSchema.FrequencyType?
        let recurrenceDays: [Int16]
        let trackGoalValue: Int32?
        let trackGoalUnit: String?

        enum CodingKeys: String, CodingKey {
            case id
            case userId = "user_id"
            case habitType = "habit_type"
            case timezone
            case createdAt = "created_at"
            case recurrenceFrequency = "recurrence_frequency"
            case recurrenceDays = "recurrence_days"
            case trackGoalValue = "goal_value"
            case trackGoalUnit = "goal_unit"
        }
    }

    private func mapSummary(_ row: HabitSummaryRow) -> HabitSummary {
        let frequency = row.recurrenceFrequency.map { SupabaseEnumMapper.toDomain($0) } ?? .none
        return HabitSummary(
            id: row.id,
            userId: row.userId,
            habitType: mapHabitType(row.habitType),
            timezone: row.timezone ?? TimeZone.current.identifier,
            createdAt: parseDate(row.createdAt),
            recurrenceFrequency: frequency,
            recurrenceDays: Set(row.recurrenceDays),
            trackGoalValue: row.trackGoalValue.map { Int($0) },
            trackGoalUnit: row.trackGoalUnit
        )
    }
}

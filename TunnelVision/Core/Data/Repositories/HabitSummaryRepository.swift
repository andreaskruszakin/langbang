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
        let habits: [HabitRow] = try await client
            .from("habits")
            .select("id,user_id,habit_type,timezone,created_at")
            .eq("user_id", value: userId)
            .execute()
            .value
        return try await buildSummaries(from: habits)
    }

    public func fetchHabitSummaries(ids: [UUID]) async throws -> [HabitSummary] {
        guard !ids.isEmpty else { return [] }
        let habits: [HabitRow] = try await client
            .from("habits")
            .select("id,user_id,habit_type,timezone,created_at")
            .in("id", values: ids)
            .execute()
            .value
        return try await buildSummaries(from: habits)
    }

    private func buildSummaries(from habits: [HabitRow]) async throws -> [HabitSummary] {
        guard !habits.isEmpty else { return [] }
        let habitIds = habits.map(\.id)

        async let recurrencesTask: [PublicSchema.HabitRecurrencesSelect] = client
            .from("habit_recurrences")
            .select()
            .in("habit_id", values: habitIds)
            .execute()
            .value
        async let recurrenceDaysTask: [PublicSchema.HabitRecurrenceDaysSelect] = client
            .from("habit_recurrence_days")
            .select()
            .in("habit_id", values: habitIds)
            .execute()
            .value
        async let trackGoalsTask: [PublicSchema.HabitTrackGoalSelect] = client
            .from("habit_track_goal")
            .select()
            .in("habit_id", values: habitIds)
            .execute()
            .value

        let (recurrences, recurrenceDays, trackGoals) = try await (recurrencesTask, recurrenceDaysTask, trackGoalsTask)

        let recurrenceByHabit = Dictionary(uniqueKeysWithValues: recurrences.map { ($0.habitId, $0) })
        let daysByHabit = Dictionary(grouping: recurrenceDays, by: { $0.habitId })
        let trackGoalByHabit = Dictionary(uniqueKeysWithValues: trackGoals.map { ($0.habitId, $0) })

        return habits.map { row in
            let frequency = recurrenceByHabit[row.id].map { SupabaseEnumMapper.toDomain($0.frequency) } ?? .none
            let days = Set((daysByHabit[row.id] ?? []).map { $0.dow })
            let trackGoal = trackGoalByHabit[row.id]

            return HabitSummary(
                id: row.id,
                userId: row.userId,
                habitType: mapHabitType(row.habitType),
                timezone: row.timezone ?? TimeZone.current.identifier,
                createdAt: parseDate(row.createdAt),
                recurrenceFrequency: frequency,
                recurrenceDays: days,
                trackGoalValue: trackGoal.map { Int($0.goalValue) },
                trackGoalUnit: trackGoal?.goalUnit
            )
        }
    }

    private func mapHabitType(_ type: PublicSchema.HabitType?) -> HabitType {
        guard let type else { return .track }
        return HabitType(rawValue: type.rawValue) ?? .track
    }

    private func parseDate(_ dateString: String?) -> Date {
        dateString?.iso8601ToDate() ?? Date()
    }

    private struct HabitRow: Decodable {
        let id: UUID
        let userId: UUID
        let habitType: PublicSchema.HabitType?
        let timezone: String?
        let createdAt: String?

        enum CodingKeys: String, CodingKey {
            case id
            case userId = "user_id"
            case habitType = "habit_type"
            case timezone
            case createdAt = "created_at"
        }
    }
}

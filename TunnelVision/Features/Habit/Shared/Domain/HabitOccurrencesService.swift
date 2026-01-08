import Foundation
import Supabase

/// CRUD helpers for `habit_occurrences`.
final class HabitOccurrencesService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    /// Returns occurrences for a habit across a day-key range (inclusive).
    func list(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [DBHabitOccurrence] {
        _ = getCurrentUserId() // RLS enforces access
        let res = try await client.from("habit_occurrences")
            .select("id,habit_id,day_key,start_at,end_at")
            .eq("habit_id", value: habitId.uuidString)
            .gte("day_key", value: fromDayKey)
            .lte("day_key", value: toDayKey)
            .order("day_key", ascending: true)
            .execute()
        return try JSONDecoder.tv().decode([DBHabitOccurrence].self, from: res.data)
    }

    /// Ensures an occurrence row exists for (habit, day_key). Returns the row.
    func upsert(habitId: UUID, dayKey: String, startAt: Date? = nil) async throws -> DBHabitOccurrence {
        struct Insert: Encodable { let habit_id: String; let day_key: String; let start_at: String? }
        let start = startAt.map { ISO8601DateFormatter().string(from: $0) }
        let payload = Insert(habit_id: habitId.uuidString, day_key: dayKey, start_at: start)
        // insert .. on conflict do nothing → select
        _ = try? await client.from("habit_occurrences").insert(payload).execute()
        let res = try await client.from("habit_occurrences").select().eq("habit_id", value: habitId.uuidString).eq("day_key", value: dayKey).single().execute()
        return try JSONDecoder.tv().decode(DBHabitOccurrence.self, from: res.data)
    }

    /// Updates start/end times for an existing occurrence.
    func updateTimes(id: UUID, startAt: Date?, endAt: Date?) async throws -> DBHabitOccurrence {
        let iso = ISO8601DateFormatter()
        struct Update: Encodable { let start_at: String?; let end_at: String? }
        let payload = Update(
            start_at: startAt.map { iso.string(from: $0) },
            end_at: endAt.map { iso.string(from: $0) }
        )
        let res = try await client
            .from("habit_occurrences")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()
        return try JSONDecoder.tv().decode(DBHabitOccurrence.self, from: res.data)
    }

    func delete(id: UUID) async throws {
        _ = try await client.from("habit_occurrences").delete().eq("id", value: id.uuidString).execute()
    }
}



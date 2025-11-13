import Foundation
import Supabase

/// CRUD helpers for `habit_progress`.
final class HabitProgressService {
    private let client: SupabaseClient

    init(client: SupabaseClient) { self.client = client }

    /// Returns progress rows for an occurrence.
    func list(occurrenceId: UUID) async throws -> [DBHabitProgress] {
        let res = try await client.from("habit_progress")
            .select("id,occurrence_id,value,unit,completed,completed_at")
            .eq("occurrence_id", value: occurrenceId.uuidString)
            .execute()
        return try JSONDecoder.tv().decode([DBHabitProgress].self, from: res.data)
    }

    /// Upserts a progress row for an occurrence.
    func upsert(occurrenceId: UUID, value: Double, unit: DBProgressUnit, completed: Bool) async throws -> DBHabitProgress {
        let iso = ISO8601DateFormatter()
        let completedAt = completed ? iso.string(from: Date()) : nil
        struct Insert: Encodable { let occurrence_id: String; let value: Double; let unit: String; let completed: Bool; let completed_at: String? }
        let payload = Insert(occurrence_id: occurrenceId.uuidString, value: value, unit: unit.rawValue, completed: completed, completed_at: completedAt)
        // Try update-if-exists by selecting current id first
        if let existing = try? await currentId(occurrenceId: occurrenceId) {
            struct Update: Encodable { let value: Double?; let unit: String?; let completed: Bool?; let completed_at: String? }
            let update = Update(value: value, unit: unit.rawValue, completed: completed, completed_at: completedAt)
            let res = try await client.from("habit_progress").update(update).eq("id", value: existing.uuidString).select().single().execute()
            return try JSONDecoder.tv().decode(DBHabitProgress.self, from: res.data)
        }
        let res = try await client.from("habit_progress").insert(payload).select().single().execute()
        return try JSONDecoder.tv().decode(DBHabitProgress.self, from: res.data)
    }

    func delete(occurrenceId: UUID) async throws {
        _ = try await client.from("habit_progress").delete().eq("occurrence_id", value: occurrenceId.uuidString).execute()
    }

    private func currentId(occurrenceId: UUID) async throws -> UUID? {
        let res = try await client.from("habit_progress").select("id").eq("occurrence_id", value: occurrenceId.uuidString).limit(1).execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }
}



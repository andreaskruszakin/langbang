import Foundation
import Supabase

/// Lightweight CRUD around `public.habits` using strongly typed models.
/// Use alongside the existing `HabitService` (which handles creation from HabitDraft).
final class HabitsCrudService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    /// Returns current user's habits ordered by creation date desc.
    func listMine(limit: Int = 100) async throws -> [DBHabit] {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let res = try await client.from("habits")
            .select("id,user_id,created_at,title,emoji,frequency_type,habit_type,timezone")
            .eq("user_id", value: uid.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        return try JSONDecoder.tv().decode([DBHabit].self, from: res.data)
    }

    /// Reads one habit by id (if visible to caller by RLS).
    func read(id: UUID) async throws -> DBHabit? {
        let res = try await client.from("habits")
            .select("id,user_id,created_at,title,emoji,frequency_type,habit_type,timezone")
            .eq("id", value: id.uuidString)
            .limit(1)
            .execute()
        return try JSONDecoder.tv().decode([DBHabit].self, from: res.data).first
    }

    /// Inserts a basic habit row; for richer creation prefer `HabitService.createHabit(from:)`.
    func insert(title: String?, emoji: String?, frequency: DBFrequencyType, type: DBHabitType?, timezone: String?, visibility: DBVisibility? = nil, visionGroupId: UUID? = nil) async throws -> DBHabit {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        struct Insert: Encodable { let user_id: String; let title: String?; let emoji: String?; let frequency_type: String; let habit_type: String?; let timezone: String?; let visibility: String?; let vision_group_id: String? }
        let payload = Insert(
            user_id: uid.uuidString,
            title: title,
            emoji: normalizedEmoji(emoji),
            frequency_type: frequency.rawValue,
            habit_type: type?.rawValue,
            timezone: timezone,
            visibility: visibility?.rawValue,
            vision_group_id: visionGroupId?.uuidString
        )
        let res = try await client.from("habits").insert(payload).select().single().execute()
        return try JSONDecoder.tv().decode(DBHabit.self, from: res.data)
    }

    /// Updates mutable fields for a habit the caller owns.
    func update(id: UUID, title: String?, emoji: String?, frequency: DBFrequencyType?, type: DBHabitType?, timezone: String?, visibility: DBVisibility? = nil, visionGroupId: UUID? = nil) async throws -> DBHabit {
        struct Update: Encodable { let title: String?; let emoji: String?; let frequency_type: String?; let habit_type: String?; let timezone: String? }
        struct UpdateExt: Encodable { let title: String?; let emoji: String?; let frequency_type: String?; let habit_type: String?; let timezone: String?; let visibility: String?; let vision_group_id: String? }
        let payload = UpdateExt(
            title: title,
            emoji: normalizedEmoji(emoji),
            frequency_type: frequency?.rawValue,
            habit_type: type?.rawValue,
            timezone: timezone,
            visibility: visibility?.rawValue,
            vision_group_id: visionGroupId?.uuidString
        )
        let res = try await client
            .from("habits")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()
        return try JSONDecoder.tv().decode(DBHabit.self, from: res.data)
    }

    /// Deletes a habit the caller owns. Child rows may cascade depending on FK setup.
    func delete(id: UUID) async throws {
        _ = try await client.from("habits").delete().eq("id", value: id.uuidString).execute()
    }
    
    // MARK: - Vision Group Operations
    
    /// Counts how many habits belong to a specific vision group
    func countHabitsInVision(_ visionGroupId: UUID) async throws -> Int {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let res = try await client
            .from("habits")
            .select("id", head: true, count: .exact)
            .eq("user_id", value: uid.uuidString)
            .eq("vision_group_id", value: visionGroupId.uuidString)
            .execute()
        return res.count ?? 0
    }
    
    /// Returns all habits that belong to a specific vision group
    func habitsInVision(_ visionGroupId: UUID) async throws -> [DBHabit] {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let res = try await client
            .from("habits")
            .select("id,user_id,created_at,title,emoji,frequency_type,habit_type,timezone,vision_group_id")
            .eq("user_id", value: uid.uuidString)
            .eq("vision_group_id", value: visionGroupId.uuidString)
            .execute()
        return try JSONDecoder.tv().decode([DBHabit].self, from: res.data)
    }
    
    /// Updates all habits from one vision group to another.
    /// Used when a vision is deleted to migrate habits to a fallback vision.
    func migrateHabitsToVision(from oldVisionId: UUID, to newVisionId: UUID) async throws -> Int {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        
        struct UpdateVision: Encodable {
            let vision_group_id: String
        }
        
        let res = try await client
            .from("habits")
            .update(UpdateVision(vision_group_id: newVisionId.uuidString))
            .eq("user_id", value: uid.uuidString)
            .eq("vision_group_id", value: oldVisionId.uuidString)
            .select("id")
            .execute()
        
        // Count affected rows
        let affected = try JSONDecoder.tv().decode([[String: String]].self, from: res.data)
        
        #if DEBUG
        print("🔄 [HabitsCrud] Migrated \(affected.count) habits from vision \(oldVisionId) to \(newVisionId)")
        #endif
        
        return affected.count
    }

    private func normalizedEmoji(_ emoji: String?) -> String {
        let trimmed = (emoji ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? HabitDraft.defaultEmoji : trimmed
    }
}



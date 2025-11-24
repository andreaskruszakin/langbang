import Foundation
import Supabase

/// CRUD service for `public.vision_groups`
final class VisionGroupsService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    func listMine(limit: Int = 100) async throws -> [DBVisionGroup] {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let res = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: uid.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: res.data)
    }

    func create(name: String, emoji: String?) async throws -> DBVisionGroup {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        struct Insert: Encodable { let user_id: String; let name: String; let emoji: String? }
        let res = try await client
            .from("vision_groups").insert(Insert(user_id: uid.uuidString, name: name, emoji: emoji)).select().single().execute()
        return try JSONDecoder.tv().decode(DBVisionGroup.self, from: res.data)
    }

    func rename(id: UUID, name: String, emoji: String?) async throws -> DBVisionGroup {
        struct Update: Encodable { let name: String; let emoji: String? }
        let res = try await client.from("vision_groups").update(Update(name: name, emoji: emoji)).eq("id", value: id.uuidString).select().single().execute()
        return try JSONDecoder.tv().decode(DBVisionGroup.self, from: res.data)
    }

    func delete(id: UUID) async throws {
        _ = try await client.from("vision_groups").delete().eq("id", value: id.uuidString).execute()
    }

    /// Returns the per-user default "Foundation" vision group, creating it if needed.
    /// - Note: This does **not** attach any habits; callers are responsible for wiring habits to the id.
    func ensureFoundationGroup() async throws -> DBVisionGroup {
        let groups = try await listMine()

        // Prefer an existing group whose name is (case-insensitively) "Foundation".
        if let existing = groups.first(where: {
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
                .localizedCaseInsensitiveCompare("Foundation") == .orderedSame
        }) {
            // Ensure it carries the desired emoji; keep name as-is.
            if (existing.emoji?.isEmpty ?? true) {
                return try await rename(id: existing.id, name: existing.name, emoji: "🪨")
            }
            return existing
        }

        // Otherwise create the canonical default group.
        return try await create(name: "Foundation", emoji: "🪨")
    }
}



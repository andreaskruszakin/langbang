import Foundation
import Supabase

/// Thread-safe cache actor for Foundation groups
private actor FoundationGroupCache {
    private var storage: [UUID: DBVisionGroup] = [:]

    func get(_ userId: UUID) -> DBVisionGroup? {
        storage[userId]
    }

    func set(_ userId: UUID, group: DBVisionGroup) {
        storage[userId] = group
    }

    func clear() {
        storage.removeAll()
    }
}

/// CRUD service for `public.vision_groups`
final class VisionGroupsService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    /// In-memory cache for the Foundation group to avoid repeated network calls
    private let cache = FoundationGroupCache()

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

    /// Clears the Foundation group cache (call after user logout)
    func clearCache() async {
        await cache.clear()
    }

    /// Returns the per-user default "Foundation" vision group, creating it if needed.
    /// Results are cached in memory to avoid repeated network calls during habit creation.
    /// - Note: This does **not** attach any habits; callers are responsible for wiring habits to the id.
    func ensureFoundationGroup() async throws -> DBVisionGroup {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }

        // Check cache first (fast path)
        if let cached = await cache.get(uid) {
            return cached
        }

        // Try to find or create the Foundation group
        let group = try await findOrCreateFoundationGroup(userId: uid)

        // Cache the result
        await cache.set(uid, group: group)

        return group
    }

    private func findOrCreateFoundationGroup(userId: UUID) async throws -> DBVisionGroup {
        // First, try to find existing Foundation group with a single optimized query
        let res = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .ilike("name", pattern: "Foundation")
            .limit(1)
            .execute()

        let existing = try? JSONDecoder.tv().decode([DBVisionGroup].self, from: res.data).first

        if var group = existing {
            // If emoji is missing, update it (but don't block on this)
            if group.emoji?.isEmpty ?? true {
                // Fire-and-forget emoji update - don't wait for it
                Task {
                    _ = try? await rename(id: group.id, name: group.name, emoji: "🪨")
                }
                // Return immediately with the group (emoji will be set locally)
                group.emoji = "🪨"
            }
            return group
        }

        // No existing group - create one
        return try await create(name: "Foundation", emoji: "🪨")
    }
}



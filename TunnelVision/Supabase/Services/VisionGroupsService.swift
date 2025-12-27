import Foundation
import Supabase

/// Thread-safe cache actor for default vision groups
private actor DefaultVisionCache {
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

    /// Default vision name and emoji for new users (fallback if no selection during onboarding)
    static let defaultVisionName = "Better Me"
    static let defaultVisionEmoji = "⛰️"
    
    /// Legacy name to migrate from
    private static let legacyVisionName = "Foundation"
    
    /// User's selected vision from onboarding (set via AuthFlowManager)
    /// If set, this will be used instead of "Better Me" for the first vision
    private var onboardingVisionName: String?
    private var onboardingVisionEmoji: String?
    
    /// Set the user's vision selection from onboarding (call before ensureDefaultVisionGroup)
    func setOnboardingVision(name: String?, emoji: String?) {
        onboardingVisionName = name
        onboardingVisionEmoji = emoji
    }

    /// In-memory cache for the default vision group to avoid repeated network calls
    private let cache = DefaultVisionCache()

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

    /// Clears the default vision group cache (call after user logout)
    func clearCache() async {
        await cache.clear()
    }

    /// Returns the per-user default vision group ("Better Me"), creating it if needed.
    /// Also migrates legacy "Foundation" groups to the new name.
    /// Results are cached in memory to avoid repeated network calls during habit creation.
    /// - Note: This does **not** attach any habits; callers are responsible for wiring habits to the id.
    func ensureDefaultVisionGroup() async throws -> DBVisionGroup {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }

        // Check cache first (fast path)
        if let cached = await cache.get(uid) {
            return cached
        }

        // Try to find or create the default group
        let group = try await findOrCreateDefaultVisionGroup(userId: uid)

        // Cache the result
        await cache.set(uid, group: group)

        return group
    }
    
    /// Fetches the most recently created vision group for the user.
    /// Returns the default vision if none found.
    func fetchLastUsedVision() async throws -> DBVisionGroup {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        
        // Get the most recent vision (by created_at)
        let res = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: uid.uuidString)
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
        
        if let group = try? JSONDecoder.tv().decode([DBVisionGroup].self, from: res.data).first {
            return group
        }
        
        // No visions exist - create and return the default
        return try await ensureDefaultVisionGroup()
    }
    
    /// Fetches the most recently created vision group, excluding a specific one.
    /// This is used when deleting a vision to find the fallback.
    /// - Parameter excludingId: The vision ID to exclude (typically the one being deleted)
    /// - Returns: The most recent vision excluding the specified one, or creates "Better Me" if none exist
    func fetchMostRecentVision(excluding excludingId: UUID) async throws -> DBVisionGroup {
        guard let uid = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        
        // Get the most recent vision excluding the specified one
        let res = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: uid.uuidString)
            .neq("id", value: excludingId.uuidString)
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
        
        if let group = try? JSONDecoder.tv().decode([DBVisionGroup].self, from: res.data).first {
            return group
        }
        
        // No other visions exist - create and return the default "Better Me"
        return try await ensureDefaultVisionGroup()
    }

    private func findOrCreateDefaultVisionGroup(userId: UUID) async throws -> DBVisionGroup {
        // First, check if user has ANY existing visions
        let existingRes = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .limit(1)
            .execute()
        
        if let existing = try? JSONDecoder.tv().decode([DBVisionGroup].self, from: existingRes.data).first {
            // User already has at least one vision - return it
            return existing
        }
        
        // Check for legacy "Foundation" group and migrate it
        let foundationRes = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .ilike("name", pattern: Self.legacyVisionName)
            .limit(1)
            .execute()

        if let legacyGroup = try? JSONDecoder.tv().decode([DBVisionGroup].self, from: foundationRes.data).first {
            // Migrate: rename "Foundation" to "Better Me" with new emoji
            return try await rename(id: legacyGroup.id, name: Self.defaultVisionName, emoji: Self.defaultVisionEmoji)
        }

        // ✅ No existing visions - create first vision based on onboarding selection or fallback
        let visionName = onboardingVisionName ?? Self.defaultVisionName
        let visionEmoji = onboardingVisionEmoji ?? Self.defaultVisionEmoji
        
        #if DEBUG
        if onboardingVisionName != nil {
            print("✨ [VisionGroups] Creating first vision from onboarding: \(visionEmoji) \(visionName)")
        } else {
            print("✨ [VisionGroups] Creating default vision: \(visionEmoji) \(visionName)")
        }
        #endif
        
        // Clear the onboarding selection after use (so future calls use default)
        onboardingVisionName = nil
        onboardingVisionEmoji = nil
        
        return try await create(name: visionName, emoji: visionEmoji)
    }
    
    // MARK: - Legacy Support
    
    /// Legacy method - redirects to ensureDefaultVisionGroup
    @available(*, deprecated, renamed: "ensureDefaultVisionGroup")
    func ensureFoundationGroup() async throws -> DBVisionGroup {
        try await ensureDefaultVisionGroup()
    }
}



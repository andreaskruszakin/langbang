import Foundation
import Supabase

/// Thread-safe cache actor for default vision groups
private actor DefaultVisionCache {
    private var storage: [UUID: VisionGroup] = [:]

    func get(_ userId: UUID) -> VisionGroup? {
        storage[userId]
    }

    func set(_ userId: UUID, group: VisionGroup) {
        storage[userId] = group
    }

    func clear() {
        storage.removeAll()
    }
}

/// CRUD service for `public.vision_groups`
@MainActor
final class VisionGroupsService {
    private let visionRepository: VisionRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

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

    init(
        visionRepository: VisionRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil
    ) {
        let supabase = SupabaseManager.shared
        
        if let visionRepository {
            self.visionRepository = visionRepository
        } else {
            self.visionRepository = supabase.repositoryRegistry.visionRepository
        }
        
        if let sessionProvider {
            self.sessionProvider = sessionProvider
        } else {
            self.sessionProvider = supabase.authStore
        }
    }

    func listMine() async throws -> [VisionGroup] {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await self.visionRepository.fetchVisionGroups(userId: uid)
    }
    
    // Legacy support wrapper
    func listMine(limit: Int) async throws -> [VisionGroup] {
        // Ignoring limit for now as we fetch all (dataset is small)
        return try await listMine()
    }

    func listVisionGroupMetas(userId: UUID) async throws -> [VisionGroupMetaRow] {
        // Map domain models to legacy meta rows if needed, or use the legacy repo method until removed
        let groups = try await self.visionRepository.fetchVisionGroups(userId: userId)
        return groups.map { VisionGroupMetaRow(id: $0.id, name: $0.name, emoji: $0.emoji) }
    }

    func create(name: String, emoji: String?) async throws -> VisionGroup {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        let newGroup = VisionGroup(
            id: UUID(),
            userId: uid,
            name: name,
            emoji: emoji,
            createdAt: Date()
        )
        
        return try await self.visionRepository.createVisionGroup(newGroup)
    }

    func rename(id: UUID, name: String, emoji: String?) async throws -> VisionGroup {
        // Fetch current to ensure existence and get other fields
        let current = try await self.visionRepository.fetchVisionGroup(id: id)
        
        let updated = VisionGroup(
            id: current.id,
            userId: current.userId,
            name: name,
            emoji: emoji,
            createdAt: current.createdAt
        )
        
        return try await self.visionRepository.updateVisionGroup(updated)
    }

    func delete(id: UUID) async throws {
        try await self.visionRepository.deleteVisionGroup(id: id)
    }

    /// Clears the default vision group cache (call after user logout)
    func clearCache() async {
        await cache.clear()
    }

    /// Returns the per-user default vision group ("Better Me"), creating it if needed.
    /// Also migrates legacy "Foundation" groups to the new name.
    /// Results are cached in memory to avoid repeated network calls during habit creation.
    /// - Note: This does **not** attach any habits; callers are responsible for wiring habits to the id.
    func ensureDefaultVisionGroup() async throws -> VisionGroup {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }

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
    func fetchLastUsedVision() async throws -> VisionGroup {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        // Get all visions and sort by creation date descending
        let groups = try await self.visionRepository.fetchVisionGroups(userId: uid)
        let sorted = groups.sorted { $0.createdAt > $1.createdAt }
        
        if let group = sorted.first {
            return group
        }
        
        // No visions exist - create and return the default
        return try await ensureDefaultVisionGroup()
    }
    
    /// Fetches the most recently created vision group, excluding a specific one.
    /// This is used when deleting a vision to find the fallback.
    /// - Parameter excludingId: The vision ID to exclude (typically the one being deleted)
    /// - Returns: The most recent vision excluding the specified one, or creates "Better Me" if none exist
    func fetchMostRecentVision(excluding excludingId: UUID) async throws -> VisionGroup {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        let groups = try await self.visionRepository.fetchVisionGroups(userId: uid)
        let sorted = groups
            .filter { $0.id != excludingId }
            .sorted { $0.createdAt > $1.createdAt }
        
        if let group = sorted.first {
            return group
        }
        
        // No other visions exist - create and return the default "Better Me"
        return try await ensureDefaultVisionGroup()
    }

    private func findOrCreateDefaultVisionGroup(userId: UUID) async throws -> VisionGroup {
        // First, check if user has ANY existing visions
        let groups = try await self.visionRepository.fetchVisionGroups(userId: userId)
        
        if let existing = groups.first {
            // User already has at least one vision - return it (assuming logic is any existing is better than creating new duplicate)
            // Wait, logic in legacy was: "fetch(limit: 1)".
            // If we have any, we return the first one returned by DB (usually ordered by created_at desc).
            // So we should sort and return first.
            let sorted = groups.sorted { $0.createdAt > $1.createdAt }
            return sorted.first ?? existing
        }
        
        // Check for legacy "Foundation" group and migrate it
        // In legacy: `fetchVisionGroups(userId: userId, nameILike: Self.legacyVisionName, limit: 1)`
        // Here we filter locally.
        let foundationGroups = groups.filter { $0.name.localizedCaseInsensitiveContains(Self.legacyVisionName) }

        if let legacyGroup = foundationGroups.first {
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
    func ensureFoundationGroup() async throws -> VisionGroup {
        try await ensureDefaultVisionGroup()
    }
}
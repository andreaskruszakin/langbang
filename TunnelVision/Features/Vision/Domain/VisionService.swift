import Foundation

// MARK: - Default Vision Cache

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

// MARK: - Defaults + Protocol

public struct VisionDefaults {
    public static let name = "Better Me"
    public static let emoji = "⛰️"
}

public protocol DefaultVisionProviding: Sendable {
    func ensureDefaultVisionGroup() async throws -> VisionGroup
}

// MARK: - Vision Service

/// Unified service for vision group operations.
/// Merged from VisionService + VisionGroupsService.
@MainActor
public final class VisionService: DefaultVisionProviding {
    private let habitRepository: HabitRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    
    /// Legacy name to migrate from
    private static let legacyVisionName = "Foundation"
    
    /// User's selected vision from onboarding
    private var onboardingVisionName: String?
    private var onboardingVisionEmoji: String?
    
    /// In-memory cache for the default vision group
    private let cache = DefaultVisionCache()
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitRepository = habitRepository
        self.visionRepository = visionRepository 
        self.sessionProvider = sessionProvider 
    }
    
    // MARK: - Onboarding
    
    /// Set the user's vision selection from onboarding (call before ensureDefaultVisionGroup)
    public func setOnboardingVision(name: String?, emoji: String?) {
        onboardingVisionName = name
        onboardingVisionEmoji = emoji
    }
    
    // MARK: - CRUD Operations
    
    func listMine() async throws -> [VisionGroup] {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await visionRepository.fetchVisionGroups(userId: uid)
    }
    
    func listMine(limit: Int) async throws -> [VisionGroup] {
        // Ignoring limit - dataset is small
        return try await listMine()
    }
    
    func listVisionGroupMetas(userId: UUID) async throws -> [VisionGroupMetaRow] {
        let groups = try await visionRepository.fetchVisionGroups(userId: userId)
        return groups.map { VisionGroupMetaRow(id: $0.id, name: $0.name, emoji: $0.emoji) }
    }

    func countHabits(in visionId: UUID) async throws -> Int {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await habitRepository.fetchHabitCount(userId: uid, visionGroupId: visionId)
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
        
        return try await visionRepository.createVisionGroup(newGroup)
    }
    
    func rename(id: UUID, name: String, emoji: String?) async throws -> VisionGroup {
        let current = try await visionRepository.fetchVisionGroup(id: id)
        
        let updated = VisionGroup(
            id: current.id,
            userId: current.userId,
            name: name,
            emoji: emoji,
            createdAt: current.createdAt
        )
        
        return try await visionRepository.updateVisionGroup(updated)
    }
    
    // MARK: - Cache Management
    
    /// Clears the default vision group cache (call after user logout)
    func clearCache() async {
        await cache.clear()
    }
    
    // MARK: - Default Vision Group
    
    /// Returns the per-user default vision group ("Better Me"), creating it if needed.
    /// Also migrates legacy "Foundation" groups to the new name.
    public func ensureDefaultVisionGroup() async throws -> VisionGroup {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }

        // Check cache first
        if let cached = await cache.get(uid) {
            return cached
        }

        let group = try await findOrCreateDefaultVisionGroup(userId: uid)
        await cache.set(uid, group: group)
        return group
    }
    
    /// Fetches the most recently created vision group for the user.
    func fetchLastUsedVision() async throws -> VisionGroup {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        let groups = try await visionRepository.fetchVisionGroups(userId: uid)
        let sorted = groups.sorted { $0.createdAt > $1.createdAt }
        
        if let group = sorted.first {
            return group
        }
        
        return try await ensureDefaultVisionGroup()
    }
    
    /// Fetches the most recently created vision group, excluding a specific one.
    func fetchMostRecentVision(excluding excludingId: UUID) async throws -> VisionGroup {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        let groups = try await visionRepository.fetchVisionGroups(userId: uid)
        let sorted = groups
            .filter { $0.id != excludingId }
            .sorted { $0.createdAt > $1.createdAt }
        
        if let group = sorted.first {
            return group
        }
        
        return try await ensureDefaultVisionGroup()
    }
    
    private func findOrCreateDefaultVisionGroup(userId: UUID) async throws -> VisionGroup {
        let groups = try await visionRepository.fetchVisionGroups(userId: userId)
        
        if let existing = groups.first {
            let sorted = groups.sorted { $0.createdAt > $1.createdAt }
            return sorted.first ?? existing
        }
        
        // Check for legacy "Foundation" group and migrate
        let foundationGroups = groups.filter { $0.name.localizedCaseInsensitiveContains(Self.legacyVisionName) }
        if let legacyGroup = foundationGroups.first {
            return try await rename(id: legacyGroup.id, name: VisionDefaults.name, emoji: VisionDefaults.emoji)
        }

        // Create first vision based on onboarding selection or fallback
        let visionName = onboardingVisionName ?? VisionDefaults.name
        let visionEmoji = onboardingVisionEmoji ?? VisionDefaults.emoji
        
        #if DEBUG
        if onboardingVisionName != nil {
            print("✨ [VisionService] Creating first vision from onboarding: \(visionEmoji) \(visionName)")
        } else {
            print("✨ [VisionService] Creating default vision: \(visionEmoji) \(visionName)")
        }
        #endif
        
        // Clear onboarding selection after use
        onboardingVisionName = nil
        onboardingVisionEmoji = nil
        
        return try await create(name: visionName, emoji: visionEmoji)
    }
    
    // MARK: - Legacy Support
    
    @available(*, deprecated, renamed: "ensureDefaultVisionGroup")
    func ensureFoundationGroup() async throws -> VisionGroup {
        try await ensureDefaultVisionGroup()
    }
}

extension VisionService: OnboardingVisionProviding {}

// MARK: - VisionManaging Protocol Conformance

extension VisionService: VisionManaging {
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID {
        if let id = visionId {
            _ = try await rename(id: id, name: name, emoji: emoji)
            return id
        } else {
            let newGroup = try await create(name: name, emoji: emoji)
            return newGroup.id
        }
    }

    func deleteVision(id: UUID) async throws {
        // First, migrate all habits from the deleted vision to the default vision
        let fallbackVision = try await ensureDefaultVisionGroup()
        if fallbackVision.id != id {
            guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
            let migratedCount = try await self.habitRepository.updateHabits(
                userId: uid,
                fromOldVisionId: id,
                toNewVisionId: fallbackVision.id
            )
            #if DEBUG
            print("🔄 [VisionService] Migrated \(migratedCount) habits to fallback vision before deletion")
            #endif
            
            if migratedCount > 0 {
                await MainActor.run {
                    NotificationCenter.default.post(name: .habitUpdated, object: nil)
                }
            }
        }
        
        try await visionRepository.deleteVisionGroup(id: id)
    }
}


public struct VisionGroupMetaRow: Codable {
    public let id: UUID
    public let name: String?
    public let emoji: String?
    
    public init(id: UUID, name: String?, emoji: String?) {
        self.id = id
        self.name = name
        self.emoji = emoji
    }
}

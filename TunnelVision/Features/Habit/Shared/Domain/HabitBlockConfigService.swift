import Foundation

/// Service for managing per-habit app blocking configuration.
/// Handles CRUD operations on the `habit_blocks` table.
@MainActor
final class HabitBlockConfigService {
    static let shared = HabitBlockConfigService()
    
    private let habitRepository: HabitRepositoryProtocol

    private init(habitRepository: HabitRepositoryProtocol? = nil) {
        if let habitRepository {
            self.habitRepository = habitRepository
        } else {
            self.habitRepository = SupabaseManager.shared.repositoryRegistry.habitRepository
        }
    }
    
    // MARK: - Types
    
    // MARK: - Public API
    
    /// Fetches all active blocks for a habit
    /// - Parameter habitId: The habit's UUID
    /// - Returns: Array of HabitBlockPayload for the habit
    func fetchBlocks(for habitId: UUID) async throws -> [HabitBlockPayload] {
        let rows = try await self.habitRepository.fetchHabitBlockConfigs(habitId: habitId, active: true)
        
        #if DEBUG
        print("[HabitBlockConfigService] fetchBlocks habitId=\(habitId) rows=\(rows.count)")
        #endif
        
        return rows.map { row in
            HabitBlockPayload(
                habitId: UUID(uuidString: row.habit_id.rawValue) ?? habitId,
                itemType: BlockItemType(rawValue: row.item_type) ?? .app,
                identifiers: row.identifiers
            )
        }
    }
    
    /// Replaces all blocks for a habit with new payloads.
    /// Deletes existing blocks and inserts new ones.
    /// - Parameters:
    ///   - habitId: The habit's UUID
    ///   - payloads: New block payloads to insert
    func replaceBlocks(for habitId: UUID, payloads: [HabitBlockPayload]) async throws {
        // Delete existing blocks for this habit
        try await self.habitRepository.deleteHabitBlockConfigs(for: habitId)
        
        #if DEBUG
        print("[HabitBlockConfigService] Deleted existing blocks for habit \(habitId)")
        #endif
        
        // Insert new blocks if any
        guard !payloads.isEmpty else {
            #if DEBUG
            print("[HabitBlockConfigService] No new blocks to insert for habit \(habitId)")
            #endif
            return
        }
        
        let rowsToInsert = payloads.map { payload in
            HabitBlockConfigRow(
                habit_id: habitId,
                item_type: payload.itemType.rawValue,
                identifiers: payload.identifiers,
                active: true
            )
        }
        try await self.habitRepository.insertHabitBlockConfigs(rows: rowsToInsert)
        
        #if DEBUG
        print("[HabitBlockConfigService] Inserted \(rowsToInsert.count) block(s) for habit \(habitId)")
        #endif
    }
    
    /// Deletes all blocks for a habit
    /// - Parameter habitId: The habit's UUID
    func deleteBlocks(for habitId: UUID) async throws {
        try await self.habitRepository.deleteHabitBlockConfigs(for: habitId)
        
        #if DEBUG
        print("[HabitBlockConfigService] Deleted all blocks for habit \(habitId)")
        #endif
    }
    
    /// Checks if a habit has any active blocks configured
    /// - Parameter habitId: The habit's UUID
    /// - Returns: True if the habit has at least one active block
    func hasBlocks(for habitId: UUID) async -> Bool {
        do {
            let blocks = try await fetchBlocks(for: habitId)
            return !blocks.isEmpty
        } catch {
            #if DEBUG
            print("[HabitBlockConfigService] Error checking blocks: \(error)")
            #endif
            return false
        }
    }
    
    /// Counts total blocked items (apps + categories) for a habit
    /// - Parameter habitId: The habit's UUID
    /// - Returns: Count of blocked items
    func countBlockedItems(for habitId: UUID) async -> Int {
        do {
            let blocks = try await fetchBlocks(for: habitId)
            return blocks.reduce(0) { $0 + $1.identifiers.count }
        } catch {
            #if DEBUG
            print("[HabitBlockConfigService] Error counting blocks: \(error)")
            #endif
            return 0
        }
    }
}


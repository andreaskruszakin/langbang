import Foundation

/// Service for managing per-habit app blocking configuration.
/// Handles CRUD operations on the habit_blocks table.
@MainActor
final class HabitBlockConfigService {
    static let shared = HabitBlockConfigService()
    
    private init() {}
    
    // MARK: - Types
    
    private struct HabitBlockRow: Decodable {
        let habit_id: String
        let item_type: String
        let identifiers: [String]
        let active: Bool?
    }
    
    private struct HabitBlockInsert: Encodable {
        let habit_id: String
        let item_type: String
        let identifiers: [String]
        let active: Bool
    }
    
    // MARK: - Public API
    
    /// Fetches all active blocks for a habit
    /// - Parameter habitId: The habit's UUID
    /// - Returns: Array of HabitBlockPayload for the habit
    func fetchBlocks(for habitId: UUID) async throws -> [HabitBlockPayload] {
        let client = SupabaseManager.shared.client
        
        // ✅ CRITICAL: Use lowercased UUID string - database stores lowercase UUIDs
        let response = try await client
            .from("habit_blocks")
            .select("habit_id,item_type,identifiers,active")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("active", value: true)
            .execute()
        
        let rows = try JSONDecoder.tv().decode([HabitBlockRow].self, from: response.data)
        
        #if DEBUG
        print("[HabitBlockConfigService] fetchBlocks habitId=\(habitId) rows=\(rows.count)")
        #endif
        
        return rows.map { row in
            HabitBlockPayload(
                habitId: UUID(uuidString: row.habit_id) ?? habitId,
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
        let client = SupabaseManager.shared.client
        let habitIdLower = habitId.uuidString.lowercased()
        
        // Delete existing blocks for this habit
        _ = try await client
            .from("habit_blocks")
            .delete()
            .eq("habit_id", value: habitIdLower)
            .execute()
        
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
        
        let inserts = payloads.map { payload in
            HabitBlockInsert(
                habit_id: habitIdLower,
                item_type: payload.itemType.rawValue,
                identifiers: payload.identifiers,
                active: true
            )
        }
        
        _ = try await client
            .from("habit_blocks")
            .insert(inserts)
            .execute()
        
        #if DEBUG
        print("[HabitBlockConfigService] Inserted \(inserts.count) block(s) for habit \(habitId)")
        #endif
    }
    
    /// Deletes all blocks for a habit
    /// - Parameter habitId: The habit's UUID
    func deleteBlocks(for habitId: UUID) async throws {
        let client = SupabaseManager.shared.client
        
        _ = try await client
            .from("habit_blocks")
            .delete()
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .execute()
        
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


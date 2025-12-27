import Foundation

/// Coordinates app blocking for timer/schedule habits linked to visions.
/// Integrates with AppBlockingManager and VisionService.
@MainActor
final class HabitBlockingService {
    static let shared = HabitBlockingService()
    
    private let blockingManager = AppBlockingManager.shared
    private let visionService = VisionService.shared
    
    /// Tracks which habits have active blocking
    private var activeHabitBlocks: [UUID: UUID] = [:] // habitId -> visionId
    
    private init() {}
    
    // MARK: - Public API
    
    /// Starts app blocking for a habit if it meets criteria:
    /// - Type is timer or schedule (not track)
    /// - Has a linked vision with selected apps
    /// - Parameters:
    ///   - habit: The habit instance being started
    ///   - duration: Optional duration (for timer habits)
    /// - Returns: True if blocking started (or was skipped appropriately)
    @discardableResult
    func startBlockingIfNeeded(
        for habit: HabitInstance,
        duration: TimeInterval? = nil
    ) async -> Bool {
        #if DEBUG
        print("🔒 [HabitBlockingService] startBlockingIfNeeded called for: \(habit.name) (type: \(habit.type), id: \(habit.id))")
        #endif
        
        // Only block for timer and schedule habits
        guard habit.type == .timer || habit.type == .schedule else {
            #if DEBUG
            print("⏭️ [HabitBlockingService] Skipping track habit: \(habit.name)")
            #endif
            return true
        }
        
        // Try to get visionId from habit, otherwise fetch from database
        var visionId = habit.visionGroupId
        if visionId == nil {
            #if DEBUG
            print("🔍 [HabitBlockingService] visionGroupId nil in memory, fetching from database...")
            #endif
            visionId = await fetchVisionGroupId(for: habit.id)
        }
        
        // Must have a vision linked
        guard let visionId else {
            #if DEBUG
            print("⏭️ [HabitBlockingService] No vision linked to habit: \(habit.name)")
            #endif
            return true
        }
        
        #if DEBUG
        print("🔍 [HabitBlockingService] Fetching blocks for vision: \(visionId)")
        #endif
        
        // Fetch vision blocks
        let payloads: [VisionBlockPayload]
        do {
            payloads = try await visionService.fetchBlocks(for: visionId)
            #if DEBUG
            print("📦 [HabitBlockingService] Fetched \(payloads.count) payload(s) for vision \(visionId)")
            for (i, p) in payloads.enumerated() {
                print("   [\(i)] type=\(p.itemType) identifiers=\(p.identifiers.count)")
            }
            #endif
        } catch {
            #if DEBUG
            print("⚠️ [HabitBlockingService] Failed to fetch blocks: \(error)")
            #endif
            return true // Don't fail the habit start
        }
        
        // Skip if no apps configured
        guard !payloads.isEmpty else {
            #if DEBUG
            print("⏭️ [HabitBlockingService] No apps configured for vision \(visionId)")
            #endif
            return true
        }
        
        // Calculate duration for timer habits
        var blockDuration = duration
        if habit.type == .timer, blockDuration == nil {
            switch habit.progress {
            case .time(let total, _):
                blockDuration = total
                #if DEBUG
                print("⏱️ [HabitBlockingService] Timer duration: \(total)s")
                #endif
            default:
                break
            }
        }
        
        // Start blocking
        #if DEBUG
        print("🚀 [HabitBlockingService] Calling blockingManager.startBlocking...")
        #endif
        
        let success = await blockingManager.startBlocking(
            visionId: visionId,
            payloads: payloads,
            duration: blockDuration
        )
        
        #if DEBUG
        print("✅ [HabitBlockingService] startBlocking result: \(success ? "SUCCESS" : "FAILED")")
        #endif
        
        if success {
            activeHabitBlocks[habit.id] = visionId
            // Store habit info for shield extension display and deep linking
            ShieldContextStore.shared.setActiveHabit(id: habit.id, name: habit.name, emoji: habit.emoji)
        }
        
        return success
    }
    
    /// Auto-starts blocking for schedule habits that have entered their active window.
    /// Call this when a schedule habit moves into "now" state.
    @discardableResult
    func autoStartBlockingForSchedule(_ habit: HabitInstance) async -> Bool {
        guard habit.type == .schedule else { return true }
        guard !isBlockingActive(for: habit.id) else {
            #if DEBUG
            print("⏭️ [HabitBlockingService] Already blocking for habit: \(habit.name)")
            #endif
            return true
        }
        
        #if DEBUG
        print("🕐 [HabitBlockingService] Auto-starting blocking for schedule habit: \(habit.name)")
        #endif
        
        // Calculate remaining duration from schedule window
        var remainingDuration: TimeInterval? = nil
        if case .time(_, let remaining) = habit.progress, remaining > 0 {
            remainingDuration = remaining
        }
        
        return await startBlockingIfNeeded(for: habit, duration: remainingDuration)
    }
    
    /// Stops app blocking for a habit when it completes or is stopped.
    func stopBlocking(for habitId: UUID) {
        guard let visionId = activeHabitBlocks[habitId] else {
            #if DEBUG
            print("⏭️ [HabitBlockingService] No active block for habit \(habitId)")
            #endif
            return
        }
        
        #if DEBUG
        print("🔓 [HabitBlockingService] Stopping blocking for habit \(habitId)")
        #endif
        
        blockingManager.stopBlocking(visionId: visionId)
        activeHabitBlocks.removeValue(forKey: habitId)
        
        // Clear shield context when no more active blocks
        if activeHabitBlocks.isEmpty {
            ShieldContextStore.shared.clearContext()
        }
    }
    
    /// Checks if blocking is currently active for a habit
    func isBlockingActive(for habitId: UUID) -> Bool {
        activeHabitBlocks[habitId] != nil
    }
    
    /// Returns the authorization status of the blocking manager
    var authorizationStatus: AppBlockingManager.AuthorizationStatus {
        blockingManager.authorizationStatus
    }
    
    /// Requests authorization proactively (e.g., from settings)
    func requestAuthorization() async -> Bool {
        await blockingManager.requestAuthorization()
    }
    
    // MARK: - Private Helpers
    
    /// Fetches the vision_group_id directly from the habits table
    /// Used when the in-memory HabitInstance doesn't have it (e.g., after recent edit)
    private func fetchVisionGroupId(for habitId: UUID) async -> UUID? {
        do {
            let client = SupabaseManager.shared.client
            let response = try await client.from("habits")
                .select("vision_group_id")
                .eq("id", value: habitId.uuidString.lowercased())
                .single()
                .execute()
            
            struct Row: Decodable { let vision_group_id: UUID? }
            let row = try JSONDecoder().decode(Row.self, from: response.data)
            
            #if DEBUG
            print("🔍 [HabitBlockingService] Fetched vision_group_id from DB: \(row.vision_group_id?.uuidString ?? "nil")")
            #endif
            
            return row.vision_group_id
        } catch {
            #if DEBUG
            print("⚠️ [HabitBlockingService] Failed to fetch vision_group_id: \(error)")
            #endif
            return nil
        }
    }
}

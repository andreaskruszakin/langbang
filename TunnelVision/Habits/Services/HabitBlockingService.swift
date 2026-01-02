import Foundation

/// Coordinates app blocking for timer/schedule habits.
/// Integrates with AppBlockingManager and HabitBlockConfigService.
@MainActor
final class HabitBlockingService {
    static let shared = HabitBlockingService()
    
    private let blockingManager = AppBlockingManager.shared
    private let blockConfigService = HabitBlockConfigService.shared
    
    /// Tracks which habits have active blocking (habitId set)
    private var activeHabitBlocks: Set<UUID> = []
    
    private init() {}
    
    // MARK: - Public API
    
    /// Starts app blocking for a habit if it meets criteria:
    /// - Type is timer or schedule (not track)
    /// - Has app blocks configured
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
        
        #if DEBUG
        print("🔍 [HabitBlockingService] Fetching blocks for habit: \(habit.id)")
        #endif
        
        // Fetch habit-level blocks
        let payloads: [HabitBlockPayload]
        do {
            payloads = try await blockConfigService.fetchBlocks(for: habit.id)
            #if DEBUG
            print("📦 [HabitBlockingService] Fetched \(payloads.count) payload(s) for habit \(habit.id)")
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
            print("⏭️ [HabitBlockingService] No apps configured for habit \(habit.id)")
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
            habitId: habit.id,
            payloads: payloads,
            duration: blockDuration
        )
        
        #if DEBUG
        print("✅ [HabitBlockingService] startBlocking result: \(success ? "SUCCESS" : "FAILED")")
        #endif
        
        if success {
            activeHabitBlocks.insert(habit.id)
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
        guard activeHabitBlocks.contains(habitId) else {
            #if DEBUG
            print("⏭️ [HabitBlockingService] No active block for habit \(habitId)")
            #endif
            return
        }
        
        #if DEBUG
        print("🔓 [HabitBlockingService] Stopping blocking for habit \(habitId)")
        #endif
        
        blockingManager.stopBlocking(habitId: habitId)
        activeHabitBlocks.remove(habitId)
        
        // Clear shield context when no more active blocks
        if activeHabitBlocks.isEmpty {
            ShieldContextStore.shared.clearContext()
        }
    }
    
    /// Checks if blocking is currently active for a habit
    func isBlockingActive(for habitId: UUID) -> Bool {
        activeHabitBlocks.contains(habitId)
    }
    
    /// Returns the authorization status of the blocking manager
    var authorizationStatus: AppBlockingManager.AuthorizationStatus {
        blockingManager.authorizationStatus
    }
    
    /// Requests authorization proactively (e.g., from settings)
    func requestAuthorization() async -> Bool {
        await blockingManager.requestAuthorization()
    }
}

import Foundation

/// Core implementation of the BlockingCoordinator protocol.
/// Orchestrates start/stop of blocking sessions and manages persistence.
@MainActor
public final class BlockingCoordinatorImpl: BlockingCoordinator {
    private let blockingManager: AppBlockingManager
    private let habitRepository: HabitRepositoryProtocol
    private let shieldRepository: ShieldRepository
    private let persistedTimerRepository: PersistedTimerRepository
    
    /// Tracks which habits have active blocking locally
    private var activeHabitBlocks: Set<UUID> = []
    
    public init(
        blockingManager: AppBlockingManager,
        habitRepository: HabitRepositoryProtocol,
        shieldRepository: ShieldRepository,
        persistedTimerRepository: PersistedTimerRepository
    ) {
        self.blockingManager = blockingManager
        self.habitRepository = habitRepository
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
    }
    
    // MARK: - BlockingCoordinator
    
    /// Starts app blocking for a habit using provided payloads.
    @discardableResult
    public func startBlocking(
        habitId: UUID,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        #if DEBUG
        print("🔒 [BlockingCoordinator] Starting block for habit \(habitId)")
        #endif
        
        let success = await blockingManager.startBlocking(
            habitId: habitId,
            payloads: payloads,
            duration: duration
        )
        
        if success {
            activeHabitBlocks.insert(habitId)
        }
        
        return success
    }
    
    /// Stops app blocking for a habit when it completes or is stopped.
    public func stopBlocking(habitId: UUID) {
        #if DEBUG
        print("🔓 [BlockingCoordinator] Stopping block for habit \(habitId)")
        #endif
        
        // Always attempt to stop via manager (handles cold-launch cases)
        blockingManager.stopBlocking(habitId: habitId)
        activeHabitBlocks.remove(habitId)
        
        // Remove persisted timer state
        persistedTimerRepository.remove(habitId: habitId)
        
        // Clear shield context when no more active blocks
        if activeHabitBlocks.isEmpty && !blockingManager.isBlocking {
            shieldRepository.clearContext()
        }
    }
    
    /// Checks if blocking is currently active for a habit
    public func isBlockingActive(for habitId: UUID) -> Bool {
        // We check both local state and the low-level manager for robustness
        activeHabitBlocks.contains(habitId) || blockingManager.isBlockingActive(for: habitId)
    }
    
    /// Requests FamilyControls authorization. Returns true if granted.
    public func requestAuthorization() async -> Bool {
        await blockingManager.requestAuthorization()
    }
    
    /// Returns the authorization status of the blocking system
    public var authorizationStatus: AppBlockingAuthorizationStatus {
        switch blockingManager.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .approved: return .approved
        case .denied: return .denied
        }
    }
    
    // MARK: - Legacy Support / Additional Logic
    
    /// Starts app blocking for a habit instance, including persistence logic.
    /// This bridges the Gap between the protocol and what HabitBlockingService used to do.
    @discardableResult
    public func startBlocking(
        instance: HabitInstance,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        let success = await startBlocking(habitId: instance.id, payloads: payloads, duration: duration)
        
        if success {
            shieldRepository.setActiveHabit(id: instance.id, name: instance.name, emoji: instance.emoji)
            
            // Persist timer state for cold launch recovery
            if instance.type == .timer, let blockDuration = duration {
                let appTokens = payloads
                    .filter { $0.itemType == .app }
                    .flatMap(\.identifiers)
                let categoryTokens = payloads
                    .filter { $0.itemType == .category }
                    .flatMap(\.identifiers)
                
                let startAt = instance.startAt ?? Date()
                let totalDuration: Int
                if case .time(let total, _) = instance.progress {
                    totalDuration = Int(total)
                } else {
                    totalDuration = Int(blockDuration + Date().timeIntervalSince(startAt))
                }
                
                let persistedTimer = PersistedTimer(
                    habitId: instance.id.supabaseString,
                    habitName: instance.name,
                    habitEmoji: instance.emoji,
                    startAt: startAt,
                    durationSeconds: totalDuration,
                    appTokens: appTokens,
                    categoryTokens: categoryTokens
                )
                persistedTimerRepository.save(persistedTimer)
            }
        }
        
        return success
    }
}

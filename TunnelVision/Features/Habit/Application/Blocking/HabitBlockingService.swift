import Foundation

/// Coordinates app blocking for timer/schedule habits.
/// Integrates with AppBlockingManager and HabitBlockConfigService.
@MainActor
public final class HabitBlockingService {
    private let blockingCoordinator: BlockingCoordinator
    private let blockConfigService: HabitBlockConfigService
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let shieldRepository: ShieldRepository
    private let persistedTimerRepository: PersistedTimerRepository
    private let recoveryCoordinator: RecoverableTimerCoordinator
    
    public init(
        blockingCoordinator: BlockingCoordinator,
        blockConfigService: HabitBlockConfigService,
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        shieldRepository: ShieldRepository,
        persistedTimerRepository: PersistedTimerRepository,
        recoveryCoordinator: RecoverableTimerCoordinator
    ) {
        self.blockingCoordinator = blockingCoordinator
        self.blockConfigService = blockConfigService
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
        self.recoveryCoordinator = recoveryCoordinator
    }
    
    // MARK: - Public API
    
    /// Starts app blocking for a habit using provided payloads.
    @discardableResult
    func startBlocking(
        habitId: UUID,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        await blockingCoordinator.startBlocking(
            habitId: habitId,
            payloads: payloads,
            duration: duration
        )
    }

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
        // Only block for timer and schedule habits
        guard habit.type == .timer || habit.type == .schedule else { return true }
        
        // Fetch habit-level blocks
        let payloads: [HabitBlockPayload]
        do {
            payloads = try await blockConfigService.fetchBlocks(for: habit.id)
        } catch {
            #if DEBUG
            print("⚠️ [HabitBlockingService] Failed to fetch blocks: \(error)")
            #endif
            return true // Don't fail the habit start
        }
        
        // Skip if no apps configured
        guard !payloads.isEmpty else { return true }
        
        // Calculate duration for timer habits
        var blockDuration = duration
        
        if habit.type == .timer, blockDuration == nil {
            switch habit.progress {
            case .time(let total, let remaining):
                blockDuration = (remaining > 0 && remaining < total) ? remaining : total
            default:
                break
            }
        }
        
        // Use the bridging method in Core if available, or just call the protocol
        // In Stage 2, we delegate to the core implementation.
        if let core = blockingCoordinator as? BlockingCoordinatorImpl {
            return await core.startBlocking(instance: habit, payloads: payloads, duration: blockDuration)
        }
        
        return await blockingCoordinator.startBlocking(
            habitId: habit.id,
            payloads: payloads,
            duration: blockDuration
        )
    }
    
    /// Auto-starts blocking for schedule habits that have entered their active window.
    @discardableResult
    func autoStartBlockingForSchedule(_ habit: HabitInstance) async -> Bool {
        guard habit.type == .schedule else { return true }
        guard !isBlockingActive(for: habit.id) else { return true }
        
        var remainingDuration: TimeInterval? = nil
        if case .time(_, let remaining) = habit.progress, remaining > 0 {
            remainingDuration = remaining
        }
        
        return await startBlockingIfNeeded(for: habit, duration: remainingDuration)
    }
    
    // MARK: - Local Persistence Recovery
    
    /// Re-applies blocking for active timer habits after cold launch.
    /// This is CRITICAL for maintaining blocking when app is killed and relaunched.
    func reconcileActiveTimerBlocks() async {
        await recoveryCoordinator.reconcileActiveTimerBlocks()
    }        
    /// Stops app blocking for a habit when it completes or is stopped.
    func stopBlocking(for habitId: UUID) {
        blockingCoordinator.stopBlocking(habitId: habitId)
    }
    
    /// Checks if blocking is currently active for a habit
    func isBlockingActive(for habitId: UUID) -> Bool {
        blockingCoordinator.isBlockingActive(for: habitId)
    }
    
    /// Returns the authorization status of the blocking system
    var authorizationStatus: AppBlockingManager.AuthorizationStatus {
        // AppBlockingManager.AuthorizationStatus is what the service currently returns.
        // We'll keep this mapping for now until we fully cut over.
        switch blockingCoordinator.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .approved: return .approved
        case .denied: return .denied
        }
    }
    
    /// Requests authorization proactively (e.g., from settings)
    func requestAuthorization() async -> Bool {
        await blockingCoordinator.requestAuthorization()
    }
}

import Foundation

/// Core implementation of the BlockingCoordinatorProtocol protocol.
/// Now a thin bridge to the FocusOrchestrator.
@MainActor
public final class BlockingCoordinator: BlockingCoordinatorProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let shieldRepository: ShieldRepositoryProtocol
    private let persistedTimerRepository: PersistedTimerRepositoryProtocol
    private let blockConfigService: HabitBlockConfigServiceProtocol
    private let focusOrchestrator: FocusServiceProtocol
    
    /// Tracks which habits have active blocking locally (for protocol compliance)
    private var activeHabitBlocks: Set<UUID> = []
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        shieldRepository: ShieldRepositoryProtocol,
        persistedTimerRepository: PersistedTimerRepositoryProtocol,
        blockConfigService: HabitBlockConfigServiceProtocol,
        focusOrchestrator: FocusServiceProtocol
    ) {
        self.habitRepository = habitRepository
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
        self.blockConfigService = blockConfigService
        self.focusOrchestrator = focusOrchestrator
    }
    
    // MARK: - BlockingCoordinatorProtocol
    
    public func startBlocking(
        habitId: UUID,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        // Habit-level blocking is timer-only. Schedule-based blocking is owned by Limits.
        guard let duration else { return false }
        activeHabitBlocks.insert(habitId)
        
        let appTokens = FamilyActivityUtils.decodeAppTokens(from: payloads)
        let categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: payloads)
        
        let session = FocusSession(
            id: habitId,
            name: "Habit", // Fallback metadata
            emoji: "🔒",
            type: .timer,
            expiry: Date.now.addingTimeInterval(duration),
            appTokens: appTokens,
            categoryTokens: categoryTokens
        )
        
        focusOrchestrator.send(.start(session))
        return true
    }
    
    public func startBlocking(instance: HabitInstance) async -> Bool {
        guard instance.type == .timer else { return false }
        do {
            let payloads = try await blockConfigService.fetchBlocks(for: instance.id)
            guard !payloads.isEmpty else { return false }
            
            // Calculate duration for timers
            var duration: TimeInterval? = nil
            if instance.type == .timer {
                if case .time(let total, let remaining) = instance.progress {
                    duration = remaining > 0 ? remaining : total
                }
            }
            
            return await startBlocking(instance: instance, payloads: payloads, duration: duration)
        } catch {
            return false
        }
    }
    
    public func stopBlocking(habitId: UUID) {
        focusOrchestrator.send(.stop(id: habitId))
        activeHabitBlocks.remove(habitId)
        persistedTimerRepository.remove(habitId: habitId)
        
        if activeHabitBlocks.isEmpty {
            shieldRepository.clearContext()
        }
    }
    
    public func isBlockingActive(for habitId: UUID) -> Bool {
        activeHabitBlocks.contains(habitId)
    }
    
    public func requestAuthorization() async -> Bool {
        await focusOrchestrator.requestAuthorization()
    }
    
    public var authorizationStatus: AppBlockingAuthorizationStatus {
        switch focusOrchestrator.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .approved: return .approved
        case .denied: return .denied
        }
    }
    
    @discardableResult
    public func startBlocking(
        instance: HabitInstance,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        guard instance.type == .timer else { return false }
        activeHabitBlocks.insert(instance.id)
        shieldRepository.setActiveHabit(id: instance.id, name: instance.name, emoji: instance.emoji)
        
        let appTokens = FamilyActivityUtils.decodeAppTokens(from: payloads)
        let categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: payloads)
        
        let session = FocusSession(
            id: instance.id,
            name: instance.name,
            emoji: instance.emoji,
            type: .timer,
            expiry: duration.map { Date.now.addingTimeInterval($0) },
            visionGroupId: instance.visionGroupId,
            appTokens: appTokens,
            categoryTokens: categoryTokens
        )
        
        focusOrchestrator.send(.start(session))
        return true
    }
}

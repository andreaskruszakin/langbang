import Foundation

public enum AppBlockingAuthorizationStatus {
    case notDetermined
    case approved
    case denied
}

@MainActor
public protocol BlockingCoordinator: AnyObject, Sendable {
    func startBlocking(habitId: UUID, payloads: [HabitBlockPayload], duration: TimeInterval?) async -> Bool
    func startBlocking(instance: HabitInstance) async -> Bool
    func stopBlocking(habitId: UUID)
    func isBlockingActive(for habitId: UUID) -> Bool
    func requestAuthorization() async -> Bool
    var authorizationStatus: AppBlockingAuthorizationStatus { get }
}

/// Core implementation of the BlockingCoordinator protocol.
/// Now a thin bridge to the FocusOrchestrator.
@MainActor
public final class BlockingCoordinatorImpl: BlockingCoordinator {
    private let habitRepository: HabitRepositoryProtocol
    private let shieldRepository: ShieldRepositoryProtocol
    private let persistedTimerRepository: PersistedTimerRepository
    private let blockConfigService: HabitBlockConfigService
    private let focusOrchestrator: FocusOrchestrator
    
    /// Tracks which habits have active blocking locally (for protocol compliance)
    private var activeHabitBlocks: Set<UUID> = []
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        shieldRepository: ShieldRepositoryProtocol,
        persistedTimerRepository: PersistedTimerRepository,
        blockConfigService: HabitBlockConfigService,
        focusOrchestrator: FocusOrchestrator
    ) {
        self.habitRepository = habitRepository
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
        self.blockConfigService = blockConfigService
        self.focusOrchestrator = focusOrchestrator
    }
    
    // MARK: - BlockingCoordinator
    
    public func startBlocking(
        habitId: UUID,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        activeHabitBlocks.insert(habitId)
        
        let appTokens = FamilyActivityUtils.decodeAppTokens(from: payloads)
        let categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: payloads)
        
        let session = FocusSession(
            id: habitId,
            name: "Habit", // Fallback metadata
            emoji: "🔒",
            type: duration != nil ? .timer : .schedule,
            expiry: duration.map { Date().addingTimeInterval($0) },
            appTokens: appTokens,
            categoryTokens: categoryTokens
        )
        
        focusOrchestrator.send(.start(session))
        return true
    }
    
    public func startBlocking(instance: HabitInstance) async -> Bool {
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
        @unknown default: return .notDetermined
        }
    }
    
    @discardableResult
    public func startBlocking(
        instance: HabitInstance,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        activeHabitBlocks.insert(instance.id)
        shieldRepository.setActiveHabit(id: instance.id, name: instance.name, emoji: instance.emoji)
        
        let appTokens = FamilyActivityUtils.decodeAppTokens(from: payloads)
        let categoryTokens = FamilyActivityUtils.decodeCategoryTokens(from: payloads)
        
        let session = FocusSession(
            id: instance.id,
            name: instance.name,
            emoji: instance.emoji,
            type: instance.type == .timer ? .timer : .schedule,
            expiry: duration.map { Date().addingTimeInterval($0) },
            visionGroupId: instance.visionGroupId,
            appTokens: appTokens,
            categoryTokens: categoryTokens
        )
        
        focusOrchestrator.send(.start(session))
        return true
    }
}

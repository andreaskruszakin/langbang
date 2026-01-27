import Foundation

@MainActor
final class HabitBlockingAdapter: BlockingCoordinator, RecoverableTimerCoordinator {
    private let service: HabitBlockingService
    
    init(service: HabitBlockingService) {
        self.service = service
    }
    
    func startBlocking(habitId: UUID, payloads: [HabitBlockPayload], duration: TimeInterval?) async -> Bool {
        return await service.startBlocking(habitId: habitId, payloads: payloads, duration: duration)
    }
    
    func stopBlocking(habitId: UUID) {
        service.stopBlocking(for: habitId)
    }
    
    func isBlockingActive(for habitId: UUID) -> Bool {
        return service.isBlockingActive(for: habitId)
    }
    
    func requestAuthorization() async -> Bool {
        await service.requestAuthorization()
    }
    
    func reconcileActiveTimerBlocks() async {
        await service.reconcileActiveTimerBlocks()
    }
    
    var authorizationStatus: AppBlockingAuthorizationStatus {
        switch service.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .approved: return .approved
        case .denied: return .denied
        }
    }
}

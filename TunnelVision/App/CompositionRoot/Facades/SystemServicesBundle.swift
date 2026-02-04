import Foundation

final class SystemServicesBundle: SystemServicesBundleProtocol {
    let blockingCoordinator: BlockingCoordinatorProtocol
    let scheduleBlockingService: ScheduleBlockingServiceProtocol
    let timerRecoveryCoordinator: RecoverableTimerCoordinatorProtocol
    let shieldRepository: ShieldRepositoryProtocol
    let persistedTimerRepository: PersistedTimerRepositoryProtocol
    let screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol
    let liveActivityService: HabitLiveActivityManaging
    
    init(
        blockingCoordinator: BlockingCoordinatorProtocol,
        scheduleBlockingService: ScheduleBlockingServiceProtocol,
        timerRecoveryCoordinator: RecoverableTimerCoordinatorProtocol,
        shieldRepository: ShieldRepositoryProtocol,
        persistedTimerRepository: PersistedTimerRepositoryProtocol,
        screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol,
        liveActivityService: HabitLiveActivityManaging
    ) {
        self.blockingCoordinator = blockingCoordinator
        self.scheduleBlockingService = scheduleBlockingService
        self.timerRecoveryCoordinator = timerRecoveryCoordinator
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
        self.screenTimeAuthorizationService = screenTimeAuthorizationService
        self.liveActivityService = liveActivityService
    }
}

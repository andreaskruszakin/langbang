import Foundation

final class SystemServicesBundleImpl: SystemServicesBundle {
    let blockingCoordinator: BlockingCoordinator
    let scheduleBlockingService: ScheduleBlockingService
    let timerRecoveryCoordinator: RecoverableTimerCoordinator
    let shieldRepository: ShieldRepository
    let persistedTimerRepository: PersistedTimerRepository
    
    init(
        blockingCoordinator: BlockingCoordinator,
        scheduleBlockingService: ScheduleBlockingService,
        timerRecoveryCoordinator: RecoverableTimerCoordinator,
        shieldRepository: ShieldRepository,
        persistedTimerRepository: PersistedTimerRepository
    ) {
        self.blockingCoordinator = blockingCoordinator
        self.scheduleBlockingService = scheduleBlockingService
        self.timerRecoveryCoordinator = timerRecoveryCoordinator
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
    }
}

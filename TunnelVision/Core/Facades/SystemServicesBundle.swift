import Foundation

public protocol SystemServicesBundle: AnyObject {
    var blockingCoordinator: BlockingCoordinator { get }
    var scheduleBlockingService: ScheduleBlockingService { get }
    var timerRecoveryCoordinator: RecoverableTimerCoordinator { get }
    var shieldRepository: ShieldRepository { get }
    var persistedTimerRepository: PersistedTimerRepository { get }
}

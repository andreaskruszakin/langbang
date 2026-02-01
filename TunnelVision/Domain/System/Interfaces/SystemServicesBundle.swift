import Foundation

public protocol SystemServicesBundle: AnyObject {
    var blockingCoordinator: BlockingCoordinator { get }
    var scheduleBlockingService: ScheduleBlockingService { get }
    var timerRecoveryCoordinator: RecoverableTimerCoordinator { get }
    var shieldRepository: ShieldRepositoryProtocol { get }
    var persistedTimerRepository: PersistedTimerRepository { get }
}

import Foundation

public protocol SystemServicesBundleProtocol: AnyObject {
    var blockingCoordinator: BlockingCoordinatorProtocol { get }
    var scheduleBlockingService: ScheduleBlockingServiceProtocol { get }
    var timerRecoveryCoordinator: RecoverableTimerCoordinatorProtocol { get }
    var shieldRepository: ShieldRepositoryProtocol { get }
    var persistedTimerRepository: PersistedTimerRepositoryProtocol { get }
    var screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol { get }
    var liveActivityService: HabitLiveActivityManaging { get }
}

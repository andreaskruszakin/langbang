import Foundation

public protocol RecoverableTimerCoordinator: AnyObject {
    func reconcileActiveTimerBlocks() async
}

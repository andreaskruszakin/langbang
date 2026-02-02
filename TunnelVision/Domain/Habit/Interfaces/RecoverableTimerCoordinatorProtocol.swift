import Foundation

public protocol RecoverableTimerCoordinatorProtocol: AnyObject {
    func reconcileActiveTimerBlocks() async
}

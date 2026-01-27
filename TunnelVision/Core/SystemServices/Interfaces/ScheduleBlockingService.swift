import Foundation

public protocol ScheduleBlockingService: AnyObject {
    func refreshSchedules() async
}

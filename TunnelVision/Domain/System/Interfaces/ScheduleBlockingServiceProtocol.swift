import Foundation

@MainActor
public protocol ScheduleBlockingServiceProtocol: AnyObject, Sendable {
    func refreshSchedules() async
    func clearAllSchedules()
    func removeSchedule(habitId: UUID)
}

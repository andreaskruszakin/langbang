import Foundation

@MainActor
public protocol ScheduleBlockingService: AnyObject, Sendable {
    func refreshSchedules() async
    func clearAllSchedules()
    func removeSchedule(habitId: UUID)
}

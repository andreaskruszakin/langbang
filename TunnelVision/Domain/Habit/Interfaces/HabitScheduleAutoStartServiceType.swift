import Foundation

public protocol HabitScheduleAutoStartServiceProtocol: Sendable {
    func scheduleAutoStart(_ requests: [ScheduleAutoStartRequest]) async
    func markAsReset(habitId: UUID, dayKey: String)
    func clearResetMark(habitId: UUID, dayKey: String)
}

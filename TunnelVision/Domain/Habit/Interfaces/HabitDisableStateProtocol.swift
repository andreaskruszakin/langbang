import Foundation

/// Protocol for managing per-habit disable windows (day-key based).
/// This is a local-only feature used to hide habits for a period.
public protocol HabitDisableStateProtocol: Sendable {
    func disable(habitId: UUID, untilDayKey: String)
    func disableIndefinitely(habitId: UUID)
    func clear(habitId: UUID)
    func isDisabled(habitId: UUID, dayKey: String) -> Bool
    func disabledUntilDayKey(habitId: UUID, dayKey: String) -> String?
    func isIndefiniteDayKey(_ dayKey: String) -> Bool
}

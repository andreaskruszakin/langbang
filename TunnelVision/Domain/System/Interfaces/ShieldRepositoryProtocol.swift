import Foundation

public protocol ShieldRepositoryProtocol: AnyObject, Sendable {
    func setActiveHabit(id: UUID?, name: String?, emoji: String?)
    func setActiveHabit(_ name: String?, emoji: String?)
    func setActiveVision(_ name: String?)
    func clearContext()
    
    var activeHabitId: UUID? { get }
    var activeHabitName: String? { get }
    var activeHabitEmoji: String? { get }
    var activeVisionName: String? { get }

    // MARK: - Break State
    
    func setBreakState(habitId: UUID, startTime: Date?, endTime: Date?, durationMinutes: Int)
    func removeBreakState(habitId: UUID)
    func getBreakState(habitId: UUID) -> (startTime: Date?, endTime: Date?, durationMinutes: Int)?

    // MARK: - Reset State
    
    func markAsReset(habitId: UUID, dayKey: String)
    func clearReset(habitId: UUID, dayKey: String)
    func wasResetToday(habitId: UUID, dayKey: String) -> Bool
    func clearAllResets(for habitId: UUID)
}

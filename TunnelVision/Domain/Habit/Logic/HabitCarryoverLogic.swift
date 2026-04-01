import Foundation

public struct HabitCarryoverLogic {
    /// Determines if a habit instance started on a previous day is still "active" (e.g., a schedule spanning midnight or a timer still running).
    public static func isActiveCarryover(
        type: HabitType,
        hasBeenStarted: Bool,
        startAt: Date?,
        endAt: Date?,
        progress: HabitProgress,
        now: Date = Date.now
    ) -> Bool {
        guard type == .schedule || type == .timer else { return false }
        guard hasBeenStarted else { return false }
        
        switch type {
        case .schedule:
            if let endAt = endAt { return endAt > now }
            if let startAt = startAt, case .time(let total, _) = progress {
                return startAt.addingTimeInterval(total) > now
            }
            return false
        case .timer:
            guard let startAt = startAt else { return false }
            if case .time(let total, _) = progress {
                return startAt.addingTimeInterval(total) > now
            }
            return false
        case .track:
            return false
        }
    }
}

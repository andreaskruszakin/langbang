import Foundation

/// Pure logic for habit-related time calculations.
public enum HabitTimeLogic {
    
    /// Returns (isInWindow, countdownSeconds) based on current time relative to a start and end date.
    public static func scheduleState(
        currentTime: Date,
        start: Date,
        end: Date
    ) -> (isInWindow: Bool, countdownSeconds: Int) {
        if currentTime < start {
            let diff = Int(start.timeIntervalSince(currentTime))
            return (false, max(0, diff))
        } else if currentTime <= end {
            let diff = Int(end.timeIntervalSince(currentTime))
            return (true, max(0, diff))
        } else {
            return (true, 0)
        }
    }
    
    /// Returns a progress fraction (0.0 to 1.0) for a schedule based on current time.
    public static func scheduleProgressFraction(
        currentTime: Date,
        start: Date,
        end: Date
    ) -> Double {
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        
        if currentTime < start {
            return 0
        } else if currentTime <= end {
            let elapsed = currentTime.timeIntervalSince(start)
            return max(0, min(1, elapsed / total))
        } else {
            return 1
        }
    }
}

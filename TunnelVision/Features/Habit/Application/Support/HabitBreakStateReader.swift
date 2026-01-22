import Foundation

// MARK: - HabitBreakStateReader

/// Reads break state from UserDefaults for habit rows.
/// This allows list views to show "On a break" when a habit is paused.
enum HabitBreakStateReader {
    enum HabitBreakKeys {
        static func startKey(_ id: UUID) -> String { "habitBreak_\(id.uuidString)" }
        static func endKey(_ id: UUID) -> String { "habitBreakEnd_\(id.uuidString)" }
        static func minutesKey(_ id: UUID) -> String { "habitBreakMinutes_\(id.uuidString)" }
    }
    
    // MARK: - Break State
    
    /// Check if a habit is currently on break and return the start time if so
    /// Only returns a value if the break started on the same day as the given date
    static func breakStartTime(habitId: UUID, for date: Date = Date()) -> Date? {
        let defaults = UserDefaults.standard
        
        guard let timestamp = defaults.object(forKey: HabitBreakKeys.startKey(habitId)) as? TimeInterval else {
            return nil
        }
        
        let startTime = Date(timeIntervalSince1970: timestamp)
        
        // Only return if break started on the same day
        let calendar = Calendar.current
        if calendar.isDate(startTime, inSameDayAs: date) {
            if let endTime = breakEndTime(habitId: habitId, startTime: startTime, defaults: defaults),
               Date() >= endTime {
                clearBreakState(habitId: habitId, defaults: defaults)
                return nil
            }
            return startTime
        }
        clearBreakState(habitId: habitId, defaults: defaults)
        return nil
    }

    /// Remaining break time in seconds (counts down to 0).
    /// Returns nil if no active break.
    static func breakRemainingSeconds(habitId: UUID, now: Date = Date()) -> TimeInterval? {
        let defaults = UserDefaults.standard
        guard let startTime = breakStartTime(habitId: habitId, for: now),
              let endTime = breakEndTime(habitId: habitId, startTime: startTime, defaults: defaults) else {
            return nil
        }
        let remaining = endTime.timeIntervalSince(now)
        if remaining <= 0 {
            clearBreakState(habitId: habitId, defaults: defaults)
            return nil
        }
        return remaining
    }
    
    /// Get the break end time for a habit (when break will auto-resume)
    static func breakEndTime(habitId: UUID) -> Date? {
        let defaults = UserDefaults.standard
        
        // First try direct end time
        if let timestamp = defaults.object(forKey: HabitBreakKeys.endKey(habitId)) as? TimeInterval {
            return Date(timeIntervalSince1970: timestamp)
        }
        
        // Fallback: calculate from start time + minutes
        guard let startTimestamp = defaults.object(forKey: HabitBreakKeys.startKey(habitId)) as? TimeInterval else {
            return nil
        }
        let startTime = Date(timeIntervalSince1970: startTimestamp)
        let minutes = defaults.integer(forKey: HabitBreakKeys.minutesKey(habitId))
        guard minutes > 0 else { return nil }
        return startTime.addingTimeInterval(TimeInterval(minutes * 60))
    }
    
    /// Get remaining break time in seconds (nil if no end time or expired)
    static func remainingBreakTime(habitId: UUID, now: Date = Date()) -> TimeInterval? {
        guard let endTime = breakEndTime(habitId: habitId) else { return nil }
        let remaining = endTime.timeIntervalSince(now)
        return remaining > 0 ? remaining : nil
    }
    
    /// Calculate break duration from start time (elapsed)
    static func breakDuration(from startTime: Date) -> TimeInterval {
        Date().timeIntervalSince(startTime)
    }
    
    /// Format remaining break time as "Xm Xs" (e.g., "4m 32s")
    static func formatRemainingBreakTime(_ seconds: TimeInterval) -> String {
        let totalSeconds = Int(max(0, seconds))
        let minutes = totalSeconds / 60
        let secs = totalSeconds % 60
        
        if minutes > 0 {
            return "\(minutes)m \(secs)s"
        } else {
            return "\(secs)s"
        }
    }
    
    /// Format break duration as MM:SS or HH:MM:SS (legacy)
    static func formatBreakDuration(_ duration: TimeInterval) -> String {
        TimeFormatters.remaining(duration)
    }

    private static func breakEndTime(
        habitId: UUID,
        startTime: Date,
        defaults: UserDefaults
    ) -> Date? {
        if let endTimestamp = defaults.object(forKey: HabitBreakKeys.endKey(habitId)) as? TimeInterval {
            return Date(timeIntervalSince1970: endTimestamp)
        }
        let minutes = defaults.integer(forKey: HabitBreakKeys.minutesKey(habitId))
        guard minutes > 0 else { return nil }
        return startTime.addingTimeInterval(TimeInterval(minutes * 60))
    }

    private static func clearBreakState(habitId: UUID, defaults: UserDefaults) {
        defaults.removeObject(forKey: HabitBreakKeys.startKey(habitId))
        defaults.removeObject(forKey: HabitBreakKeys.endKey(habitId))
        defaults.removeObject(forKey: HabitBreakKeys.minutesKey(habitId))
    }
}

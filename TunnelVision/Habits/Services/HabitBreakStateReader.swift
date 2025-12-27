import Foundation

// MARK: - HabitBreakStateReader

/// Reads break state from UserDefaults for habit rows
/// This allows list views to show "On a break" when a habit is paused
enum HabitBreakStateReader {
    
    // MARK: - Break State
    
    /// Check if a habit is currently on break and return the start time if so
    /// Only returns a value if the break started on the same day as the given date
    static func breakStartTime(habitId: UUID, for date: Date = Date()) -> Date? {
        let key = "habitBreak_\(habitId.uuidString)"
        let defaults = UserDefaults.standard
        
        guard let timestamp = defaults.object(forKey: key) as? TimeInterval else {
            return nil
        }
        
        let startTime = Date(timeIntervalSince1970: timestamp)
        
        // Only return if break started on the same day
        let calendar = Calendar.current
        if calendar.isDate(startTime, inSameDayAs: date) {
            return startTime
        }
        
        return nil
    }
    
    /// Calculate break duration from start time
    static func breakDuration(from startTime: Date) -> TimeInterval {
        Date().timeIntervalSince(startTime)
    }
    
    /// Format break duration as MM:SS or HH:MM:SS
    static func formatBreakDuration(_ duration: TimeInterval) -> String {
        let seconds = Int(duration)
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
}

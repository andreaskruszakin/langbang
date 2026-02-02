import Foundation

/// Pure logic for calculating streaks from completion day keys.
/// This resides in the Domain layer to ensure business logic is isolated from data sources.
public enum StreakCalculator {
    
    /// Calculates the consecutive day streak as of a given date.
    /// 
    /// A streak is defined as a continuous sequence of days, ending at the provided `date`, 
    /// where each day has at least one completion recorded in the `dayKeys` set.
    ///
    /// - Parameters:
    ///   - dayKeys: A set of day keys (YYYY-MM-DD) representing days with at least one completion.
    ///   - date: The reference date for the calculation (typically the current day).
    ///   - calendar: The calendar to use for date calculations.
    /// - Returns: The number of consecutive days of completion ending on `date`.
    public static func calculateStreak(
        from dayKeys: Set<String>, 
        asOf date: Date, 
        calendar: Calendar = .current
    ) -> Int {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        
        var streak = 0
        var currentOffset = 0
        
        while true {
            guard let checkDate = calendar.date(byAdding: .day, value: -currentOffset, to: date) else {
                break
            }
            
            let key = formatter.string(from: checkDate)
            
            if dayKeys.contains(key) {
                streak += 1
                currentOffset += 1
            } else {
                // Streak is broken
                break
            }
        }
        
        return streak
    }
}

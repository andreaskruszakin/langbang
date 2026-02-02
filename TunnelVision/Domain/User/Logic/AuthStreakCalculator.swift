import Foundation

/// Pure logic for calculating streaks based on activity dates.
public enum AuthStreakCalculator {
    /// Calculates streak considering habit completions on "missed" app-open days.
    public static func calculateStreak(
        today: String,
        lastActivityDate: String?,
        currentStreak: Int,
        gapActivityDates: Set<String>
    ) -> Int {
        if let lastDate = lastActivityDate, DomainDayKeyUtils.isYesterday(lastDate, relativeTo: today) {
            return currentStreak + 1
        }
        
        guard let lastDate = lastActivityDate else { return 1 }
        
        let daysBetween = DomainDayKeyUtils.daysBetween(lastDate, today)
        if daysBetween > 30 { return 1 }
        
        var consecutiveDays = currentStreak
        var checkDate = lastDate
        
        while true {
            guard let nextDate = DomainDayKeyUtils.nextDayKey(checkDate) else { break }
            if nextDate == today {
                consecutiveDays += 1
                break
            }
            
            if gapActivityDates.contains(nextDate) {
                consecutiveDays += 1
                checkDate = nextDate
            } else {
                return calculateStreakFromCompletions(completedDates: gapActivityDates, today: today)
            }
        }
        
        return consecutiveDays
    }
    
    /// Calculates streak backwards from today based on completed habit dates.
    public static func calculateStreakFromCompletions(completedDates: Set<String>, today: String) -> Int {
        var streak = 1
        var checkDate = today
        while let previousDate = DomainDayKeyUtils.previousDayKey(checkDate) {
            if completedDates.contains(previousDate) {
                streak += 1
                checkDate = previousDate
            } else {
                break
            }
        }
        return streak
    }
}

import Foundation

/// Pure logic for calculating habit momentum.
public enum HabitMomentumCalculator {
    /// Calculate momentum with the following rules:
    /// - Completed day: +1
    /// - Skipped day: 0 (neutral - acknowledged skip)
    /// - Missed day (not completed, not skipped): -1
    public static func calculateMomentum(
        createdAt: Date,
        scheduledDays: Set<Int>,
        completedDays: Set<String>,
        skippedDays: Set<String>,
        today: Date = Date.now,
        calendar: Calendar = {
            var cal = Calendar(identifier: .gregorian)
            cal.locale = Locale(identifier: "en_US_POSIX")
            cal.timeZone = .current
            return cal
        }()
    ) -> Int {
        let startOfCreatedAt = calendar.startOfDay(for: createdAt)
        var cursor = startOfCreatedAt
        let todayStart = calendar.startOfDay(for: today)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? today
        
        var momentum = 0
        
        // Walk from creation date to yesterday
        while cursor <= yesterday {
            let swiftWeekday = calendar.component(.weekday, from: cursor)
            let isoDow = swiftWeekdayToISO(swiftWeekday)
            
            if scheduledDays.contains(isoDow) {
                let dayKey = DomainDateUtils.dayKey(for: cursor)
                if completedDays.contains(dayKey) {
                    momentum += 1
                } else if skippedDays.contains(dayKey) {
                    // Skipped: neutral (no change)
                } else {
                    // Missed: -1
                    momentum = max(0, momentum - 1)
                }
            }
            
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor), next <= yesterday else { break }
            cursor = next
        }
        
        // Check today
        let todaySwiftWeekday = calendar.component(.weekday, from: todayStart)
        let todayIsoDow = swiftWeekdayToISO(todaySwiftWeekday)
        if scheduledDays.contains(todayIsoDow) {
            let todayKey = DomainDateUtils.dayKey(for: todayStart)
            if completedDays.contains(todayKey) {
                momentum += 1
            }
        }
        
        return momentum
    }
    
    /// Convert Swift weekday (1=Sun...7=Sat) to ISO (1=Mon...7=Sun)
    public static func swiftWeekdayToISO(_ swiftWeekday: Int) -> Int {
        swiftWeekday == 1 ? 7 : swiftWeekday - 1
    }
}

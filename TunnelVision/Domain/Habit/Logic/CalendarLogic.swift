import Foundation

public struct CalendarLogic {
    public static func generateCalendarRows(
        currentMonth: Date,
        activityDays: Set<String>,
        currentStreakDays: Set<String>
    ) -> [[CalendarDay]] {
        let calendar = Calendar.current
        
        // Get first day of month
        let components = calendar.dateComponents([.year, .month], from: currentMonth)
        guard let firstOfMonth = calendar.date(from: components) else { return [] }
        
        // Get number of days in month
        guard let range = calendar.range(of: .day, in: .month, for: firstOfMonth) else { return [] }
        
        // Get weekday of first day (1 = Sunday, 2 = Monday, etc.)
        // We want Monday = 1, so adjust
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let mondayBasedWeekday = firstWeekday == 1 ? 7 : firstWeekday - 1
        
        var allDays: [CalendarDay] = []
        let today = Date.now
        let todayKey = DomainDateUtils.dayKey(for: today)
        
        // Add empty days for padding (before first day of month)
        for _ in 1..<mondayBasedWeekday {
            allDays.append(CalendarDay(
                dayNumber: nil,
                isActivityDay: false,
                isCurrentStreak: false,
                isToday: false,
                isFuture: false
            ))
        }
        
        // Add actual days
        for day in range {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth) else { continue }
            let dayKey = DomainDateUtils.dayKey(for: date)
            let isActivityDay = activityDays.contains(dayKey)
            let isCurrentStreak = currentStreakDays.contains(dayKey)
            let isToday = dayKey == todayKey
            let isFuture = date > today
            
            allDays.append(CalendarDay(
                dayNumber: day,
                isActivityDay: isActivityDay,
                isCurrentStreak: isCurrentStreak,
                isToday: isToday,
                isFuture: isFuture
            ))
        }
        
        // Split into rows of 7 days each
        var rows: [[CalendarDay]] = []
        var currentRow: [CalendarDay] = []
        
        for day in allDays {
            currentRow.append(day)
            if currentRow.count == 7 {
                rows.append(currentRow)
                currentRow = []
            }
        }
        
        // Add remaining days (last partial row)
        if !currentRow.isEmpty {
            while currentRow.count < 7 {
                currentRow.append(CalendarDay(
                    dayNumber: nil,
                    isActivityDay: false,
                    isCurrentStreak: false,
                    isToday: false,
                    isFuture: false
                ))
            }
            rows.append(currentRow)
        }
        
        return rows
    }

    public static func calculateCurrentStreakDays(streakCount: Int) -> Set<String> {
        var days = Set<String>()
        let calendar = Calendar.current
        let today = Date.now
        
        for i in 0..<streakCount {
            if let date = calendar.date(byAdding: .day, value: -i, to: today) {
                days.insert(DomainDateUtils.dayKey(for: date))
            }
        }
        
        return days
    }
}

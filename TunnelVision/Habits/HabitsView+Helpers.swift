import SwiftUI

// MARK: - Helpers Extension

extension HabitsView {
    
    // MARK: - Computed Properties
    
    /// Date range for horizontal pager: 3 weeks (last + current + next).
    var pageableDates: [Date] {
        let cal = Date.tv_calendar
        let today = Date()
        let currentWeekMonday = Self.monday(of: today)
        guard let lastWeekMonday = cal.date(byAdding: .day, value: -7, to: currentWeekMonday) else {
            return []
        }
        return (0..<21).compactMap { cal.date(byAdding: .day, value: $0, to: lastWeekMonday) }
    }
    
    /// Upcoming items sorted by start time.
    var upcomingItemsSorted: [HabitInstance] {
        viewModel.upcomingItems.sorted { a, b in
            let da = a.startAt ?? Date.distantFuture
            let db = b.startAt ?? Date.distantFuture
            if da != db { return da < db }
            if a.name != b.name { return a.name < b.name }
            return a.id.uuidString < b.id.uuidString
        }
    }
    
    /// Combined now + upcoming items for non-today views.
    var inProgressItems: [HabitInstance] {
        viewModel.nowItems + upcomingItemsSorted
    }
    
    /// Context about the selected day (past, future, or today).
    var dayContext: (isPast: Bool, isFuture: Bool, isToday: Bool) {
        let cal = Date.tv_calendar
        let comparison = cal.compare(viewModel.selectedDate, to: Date(), toGranularity: .day)
        let hasCarryover = hasActiveCarryover
        return (
            comparison == .orderedAscending && !hasCarryover,
            comparison == .orderedDescending,
            comparison == .orderedSame || hasCarryover
        )
    }

    private var hasActiveCarryover: Bool {
        let now = Date()
        return viewModel.nowItems.contains { item in
            guard item.hasBeenStarted else { return false }
            switch item.type {
            case .schedule:
                if let endAt = item.endAt { return endAt > now }
                if let startAt = item.startAt, case .time(let total, _) = item.progress {
                    return startAt.addingTimeInterval(total) > now
                }
                return false
            case .timer:
                guard let startAt = item.startAt else { return false }
                if case .time(let total, _) = item.progress {
                    return startAt.addingTimeInterval(total) > now
                }
                return false
            case .track:
                return false
            }
        }
    }
    
    // MARK: - Formatting
    
    /// Returns display title for a date (Today, Yesterday, Tomorrow, or formatted).
    func titleFor(_ date: Date) -> String {
        let cal = Date.tv_calendar
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        if cal.isDateInTomorrow(date) { return "Tomorrow" }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
    
    // MARK: - Date Calculations
    
    /// Returns the Monday of the week containing the given date (ISO week).
    static func monday(of date: Date) -> Date {
        var cal = Date.tv_calendar
        cal.firstWeekday = 2 // Monday
        let base = date.tv_midnightUTC()
        let weekday = cal.component(.weekday, from: base)
        let daysSinceMonday = (weekday + 5) % 7
        return cal.date(byAdding: .day, value: -daysSinceMonday, to: base) ?? base
    }
}

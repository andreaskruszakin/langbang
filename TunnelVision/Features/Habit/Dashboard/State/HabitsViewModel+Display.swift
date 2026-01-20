import Foundation

// MARK: - Display Helpers Extension

/// Extension containing display-related computed properties
/// Moved from HabitsView+Helpers.swift to keep Views dumb
@MainActor
extension HabitsViewModel {
    
    // MARK: - Date Range for Pager
    
    /// Date range for horizontal pager: 3 weeks (last + current + next).
    /// Used by the View to render pageable day content.
    var pageableDates: [Date] {
        let cal = Date.tv_calendar
        let today = Date()
        let currentWeekMonday = Self.monday(of: today)
        guard let lastWeekMonday = cal.date(byAdding: .day, value: -7, to: currentWeekMonday) else {
            return []
        }
        return (0..<21).compactMap { cal.date(byAdding: .day, value: $0, to: lastWeekMonday) }
    }
    
    // MARK: - Title Formatting
    
    /// Returns display title for a date (Today, Yesterday, Tomorrow, or formatted).
    func titleFor(_ date: Date) -> String {
        let cal = Date.tv_calendar
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        if cal.isDateInTomorrow(date) { return "Tomorrow" }
        return date.toMonthDayString()
    }
    
    // MARK: - Week Calculations
    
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

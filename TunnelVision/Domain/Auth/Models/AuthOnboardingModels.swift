import Foundation

// MARK: - Models

/// Internal model for a day in the onboarding streak calendar.
public struct AuthOnboardingWeekDay: Identifiable, Sendable {
    public let id = UUID()
    public let date: Date
    public let letter: String
    public let number: Int
    public let isToday: Bool
    public let isFuture: Bool
}

// MARK: - Helpers

public enum AuthOnboardingHelper {
    /// Generates a 7-day week for onboarding display.
    public static func generateOnboardingWeek(relativeTo today: Date = Date.now, calendar: Calendar = .current) -> [AuthOnboardingWeekDay] {
        let weekday = calendar.component(.weekday, from: today)
        let daysToMonday = (weekday == 1) ? 6 : (weekday - 2)
        guard let startOfWeek = calendar.date(byAdding: .day, value: -daysToMonday, to: today) else { return [] }
        
        let letters = ["S", "M", "T", "W", "T", "F", "S"]
        return (0..<7).compactMap { i in
            guard let date = calendar.date(byAdding: .day, value: i, to: startOfWeek) else { return nil }
            let dayNumber = calendar.component(.day, from: date)
            let weekdayIndex = calendar.component(.weekday, from: date)
            return AuthOnboardingWeekDay(
                date: date,
                letter: letters[weekdayIndex - 1],
                number: dayNumber,
                isToday: calendar.isDate(date, inSameDayAs: today),
                isFuture: date > today && !calendar.isDate(date, inSameDayAs: today)
            )
        }
    }
}
import Foundation

/// Days the learner practised, on their own calendar. A day counts when one clip starts.
/// The count celebrates days done: a missed day starts a new count and nothing is ever taken away,
/// so there are no freezes and no warnings (Docs/langbang/research-gaps.md, "Don't build").
enum PracticeCalendar {
    /// "2026-12-08" for the calendar day `date` falls on.
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Days in a row up to today. If today isn't done yet the run up to yesterday still shows,
    /// so the number never drops in the morning before the first clip.
    static func streak(_ days: Set<String>, today: Date = .now, calendar: Calendar = .current) -> Int {
        var day = days.contains(key(today, calendar: calendar))
            ? today : calendar.date(byAdding: .day, value: -1, to: today) ?? today
        var count = 0
        while days.contains(key(day, calendar: calendar)) {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    /// The longest run of days in a row, ever.
    static func longest(_ days: Set<String>, calendar: Calendar = .current) -> Int {
        var best = 0
        for start in days {
            guard let date = date(for: start, calendar: calendar),
                  let before = calendar.date(byAdding: .day, value: -1, to: date),
                  !days.contains(key(before, calendar: calendar)) else { continue }
            var count = 0
            var day = date
            while days.contains(key(day, calendar: calendar)) {
                count += 1
                day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            }
            best = max(best, count)
        }
        return best
    }

    static func date(for key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The seven days of the week `date` is in, starting on the locale's first weekday.
    static func week(of date: Date, calendar: Calendar = .current) -> [Date] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [date] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }
}

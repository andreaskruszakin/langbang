import Foundation

// MARK: - Habit day models used by the Habits screen (reuse core HabitType)

enum HabitRowKind { case now, upcoming, completed }

struct HabitFriend: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let avatarURL: URL?
}

enum HabitProgress: Codable, Equatable {
    case time(total: TimeInterval, remaining: TimeInterval)
    case reps(done: Int, total: Int)

    var ratio: Double {
        switch self {
        case .time(let total, let remaining):
            guard total > 0 else { return 0 }
            return min(1, max(0, (total - remaining) / total))
        case .reps(let done, let total):
            guard total > 0 else { return 0 }
            return min(1, max(0, Double(done) / Double(total)))
        }
    }
}

// Represents a concrete habit instance for a specific day
struct HabitInstance: Identifiable, Codable, Equatable {
    let id: UUID
    let visionGroupId: UUID?
    let name: String
    let emoji: String
    let type: HabitType
    var startAt: Date?  // Scheduled start time (for display); mutable for undo operations
    let endAt: Date?
    var progress: HabitProgress
    var completed: Bool
    var skipped: Bool = false
    var friends: [HabitFriend]
    /// Whether the user has actually started this habit (pressed Start button).
    /// Distinct from `startAt` which holds the scheduled start time.
    /// For schedule/timer habits: true = show Pause/Reset, false = show Start/Skip.
    var hasBeenStarted: Bool = false
    /// Recurrence days (1=Mon … 7=Sun) used for frequency labels in list rows.
    /// Defaults to empty and is populated by `SupabaseHabitsFeedService`.
    var recurrenceDays: Set<Int> = []
    /// Track goal unit for list rows (e.g., "times", "reps"); populated by feed mapping.
    var trackGoalUnit: String? = nil
    /// Server-side updated_at for occurrence/progress (for conflict awareness).
    var occurrenceUpdatedAt: Date?
    var progressUpdatedAt: Date?
    /// Combined etag for simple CAS comparisons (max of occurrence/progress updated_at).
    var etag: Date? {
        switch (occurrenceUpdatedAt, progressUpdatedAt) {
        case let (a?, b?): return max(a, b)
        case let (a?, nil): return a
        case let (nil, b?): return b
        default: return nil
        }
    }
    
    /// Human-friendly frequency label for list rows.
    var frequencyLabel: String {
        RecurrenceLabelFormatter.label(for: recurrenceDays)
    }
}

// Bundle of a selected day + window stats for calendar
struct HabitDayBundle: Codable {
    let dateKey: String
    var now: [HabitInstance]
    var upcoming: [HabitInstance]
    var completed: [HabitInstance]
    var skipped: [HabitInstance] = []
    // Rolling window stats (yyyy-MM-dd -> completion ratio 0..1)
    let windowStats: [String: Double]

    var dayCompletion: Double {
        let total = now.count + upcoming.count + completed.count + skipped.count
        if total == 0 { return 0 }
        return Double(completed.count) / Double(total)
    }
}

// MARK: - Helpers

extension Date {
    static var tv_calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    func tv_dayKey(timeZone: TimeZone? = nil) -> String {
        if let tz = timeZone {
            return self.toDayKey(timeZone: tz)
        }
        return self.toDayKey()
    }

    func tv_midnightUTC() -> Date {
        let calendar = Date.tv_calendar
        let components = calendar.dateComponents([.year, .month, .day], from: self)
        return calendar.date(from: components) ?? self
    }
}

// MARK: - Recurrence formatting

enum RecurrenceLabelFormatter {
    /// Returns a human-friendly frequency label.
    /// - Parameters:
    ///   - days: Set of ISO weekdays (1=Mon … 7=Sun)
    ///   - placeholder: What to show when days is empty. Default "" to suppress flicker.
    /// - Examples:
    ///   - [] -> "" (or placeholder)
    ///   - 7 days -> "Daily"
    ///   - Weekdays -> "Weekdays"
    ///   - Weekends -> "Weekends"
    ///   - Single day -> "Every Tue"
    ///   - Up to 3 days -> "Every Tue, Thu, Sun"
    ///   - 4–6 days -> "4x/week"
    static func label(for days: Set<Int>, placeholder: String = "") -> String {
        if days.isEmpty { return placeholder }
        if days.count == 7 { return "Daily" }
        if days == Set([1, 2, 3, 4, 5]) { return "Weekdays" }
        if days == Set([6, 7]) { return "Weekends" }
        let names = ["", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let sorted = days.sorted()
        if sorted.count == 1, let day = sorted.first, day >= 1 && day <= 7 {
            return "Every \(names[day])"
        }
        if sorted.count <= 3 {
            let label = sorted
                .compactMap { ($0 >= 1 && $0 <= 7) ? names[$0] : nil }
                .joined(separator: ", ")
            return label.isEmpty ? placeholder : "Every \(label)"
        }
        return "\(sorted.count)x/week"
    }
}


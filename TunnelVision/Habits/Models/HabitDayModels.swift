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
    var startAt: Date?  // Mutable for undo operations
    let endAt: Date?
    var progress: HabitProgress
    var completed: Bool
    var friends: [HabitFriend]
}

// Bundle of a selected day + window stats for calendar
struct HabitDayBundle: Codable {
    let dateKey: String
    var now: [HabitInstance]
    var upcoming: [HabitInstance]
    var completed: [HabitInstance]
    // Rolling window stats (yyyy-MM-dd -> completion ratio 0..1)
    let windowStats: [String: Double]

    var dayCompletion: Double {
        let total = now.count + upcoming.count + completed.count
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
        var calendar = Date.tv_calendar
        if let tz = timeZone { calendar.timeZone = tz }
        let components = calendar.dateComponents([.year, .month, .day], from: self)
        let midnight = calendar.date(from: components) ?? self

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: midnight)
    }

    func tv_midnightUTC() -> Date {
        let calendar = Date.tv_calendar
        let components = calendar.dateComponents([.year, .month, .day], from: self)
        return calendar.date(from: components) ?? self
    }
}



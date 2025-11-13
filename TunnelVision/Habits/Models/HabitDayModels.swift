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
    let name: String
    let emoji: String
    let type: HabitType
    let startAt: Date?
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
    static let tv_calendar = Calendar(identifier: .gregorian)
    func tv_dayKey() -> String {
        let comps = Date.tv_calendar.dateComponents([.year,.month,.day], from: self)
        let date = Date.tv_calendar.date(from: comps) ?? self
        let f = DateFormatter()
        f.calendar = Date.tv_calendar
        f.timeZone = .init(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
    func tv_midnightUTC() -> Date {
        let comps = Date.tv_calendar.dateComponents([.year,.month,.day], from: self)
        return Date.tv_calendar.date(from: comps) ?? self
    }
}



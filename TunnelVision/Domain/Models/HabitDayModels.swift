import Foundation

// MARK: - Habit day models used by the Habits screen (reuse core HabitType)

public enum HabitRowKind { case now, upcoming, completed }

public struct HabitFriend: Identifiable, Codable, Equatable {
    public let id: UUID
    public let name: String
    public let avatarURL: URL?
    
    public init(id: UUID, name: String, avatarURL: URL?) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
    }
}

public enum HabitProgress: Codable, Equatable, Sendable {
    case time(total: TimeInterval, remaining: TimeInterval)
    case reps(done: Int, total: Int)

    public var ratio: Double {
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
public struct HabitInstance: Identifiable, Codable, Equatable {
    public let id: UUID
    public let visionGroupId: UUID?
    public let name: String
    public let emoji: String
    public let type: HabitType
    public var startAt: Date?  // Scheduled start time (for display); mutable for undo operations
    public let endAt: Date?
    public var progress: HabitProgress
    public var completed: Bool
    public var skipped: Bool = false
    public var friends: [HabitFriend]
    /// Whether the user has actually started this habit (pressed Start button).
    /// Distinct from `startAt` which holds the scheduled start time.
    /// For schedule/timer habits: true = show Pause/Reset, false = show Start/Skip.
    public var hasBeenStarted: Bool = false
    /// Recurrence days (1=Mon … 7=Sun) used for frequency labels in list rows.
    /// Defaults to empty and is populated by `HabitFeedRepositoryImpl`.
    public var recurrenceDays: Set<Int> = []
    /// Track goal unit for list rows (e.g., "times", "reps"); populated by feed mapping.
    public var trackGoalUnit: String? = nil
    /// Server-side updated_at for occurrence/progress (for conflict awareness).
    public var occurrenceUpdatedAt: Date?
    public var progressUpdatedAt: Date?
    /// Combined etag for simple CAS comparisons (max of occurrence/progress updated_at).
    public var etag: Date? {
        switch (occurrenceUpdatedAt, progressUpdatedAt) {
        case let (a?, b?): return max(a, b)
        case let (a?, nil): return a
        case let (nil, b?): return b
        default: return nil
        }
    }
    
    /// Human-friendly frequency label for list rows.
    public var frequencyLabel: String {
        RecurrenceLabelFormatter.label(for: recurrenceDays)
    }

    public init(
        id: UUID,
        visionGroupId: UUID?,
        name: String,
        emoji: String,
        type: HabitType,
        startAt: Date?,
        endAt: Date?,
        progress: HabitProgress,
        completed: Bool,
        skipped: Bool = false,
        friends: [HabitFriend],
        hasBeenStarted: Bool = false,
        recurrenceDays: Set<Int> = [],
        trackGoalUnit: String? = nil,
        occurrenceUpdatedAt: Date? = nil,
        progressUpdatedAt: Date? = nil
    ) {
        self.id = id
        self.visionGroupId = visionGroupId
        self.name = name
        self.emoji = emoji
        self.type = type
        self.startAt = startAt
        self.endAt = endAt
        self.progress = progress
        self.completed = completed
        self.skipped = skipped
        self.friends = friends
        self.hasBeenStarted = hasBeenStarted
        self.recurrenceDays = recurrenceDays
        self.trackGoalUnit = trackGoalUnit
        self.occurrenceUpdatedAt = occurrenceUpdatedAt
        self.progressUpdatedAt = progressUpdatedAt
    }
}

// Bundle of a selected day + window stats for calendar
public struct HabitDayBundle: Codable {
    public let dateKey: String
    public var now: [HabitInstance]
    public var upcoming: [HabitInstance]
    public var completed: [HabitInstance]
    public var skipped: [HabitInstance] = []
    // Rolling window stats (yyyy-MM-dd -> completion ratio 0..1)
    public let windowStats: [String: Double]

    public var dayCompletion: Double {
        let total = now.count + upcoming.count + completed.count + skipped.count
        if total == 0 { return 0 }
        return Double(completed.count) / Double(total)
    }

    public init(dateKey: String, now: [HabitInstance], upcoming: [HabitInstance], completed: [HabitInstance], skipped: [HabitInstance] = [], windowStats: [String : Double]) {
        self.dateKey = dateKey
        self.now = now
        self.upcoming = upcoming
        self.completed = completed
        self.skipped = skipped
        self.windowStats = windowStats
    }
}

// MARK: - Helpers

extension Date {
    public static let tv_calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    public func tv_dayKey(timeZone: TimeZone? = nil) -> String {
        if let tz = timeZone {
            return self.toDayKey(timeZone: tz)
        }
        return self.toDayKey()
    }

    public func tv_midnightUTC() -> Date {
        let calendar = Date.tv_calendar
        let components = calendar.dateComponents([.year, .month, .day], from: self)
        return calendar.date(from: components) ?? self
    }
}
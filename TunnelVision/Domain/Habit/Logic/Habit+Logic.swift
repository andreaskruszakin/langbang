import Foundation

// MARK: - Habit Recurrence Logic

extension Habit {
    /// Returns the default ISO weekdays for a given frequency.
    public static func defaultDays(for frequency: FrequencyType) -> Set<Int> {
        switch frequency {
        case .weekdays: return [1, 2, 3, 4, 5]
        case .weekends: return [6, 7]
        case .weekly: return Set(1...7)
        case .daily: return Set(1...7)
        default: return []
        }
    }
    
    /// Checks if the habit is scheduled to occur on a specific date.
    public func isScheduled(on date: Date) -> Bool {
        if recurrence.frequency == .daily { return true }
        
        var calendar = Calendar(identifier: .iso8601)
        calendar.firstWeekday = 2 // Monday
        let weekday = calendar.component(.weekday, from: date)
        let isoWeekday = weekday == 1 ? 7 : weekday - 1
        
        if recurrence.frequency == .custom {
            return recurrence.days.contains(isoWeekday)
        }
        
        if recurrence.frequency == .weekdays {
            return (1...5).contains(isoWeekday)
        }
        
        if recurrence.frequency == .weekends {
            return (6...7).contains(isoWeekday)
        }
        
        return true
    }
}

// MARK: - Habit Instance Insights

extension HabitInstance {
    /// Returns completion insights for a collection of habit instances.
    public static func calculateInsights(from instances: [HabitInstance]) -> [VisionInsight] {
        var stats: [UUID: (completed: Int, total: Int)] = [:]
        
        for habit in instances {
            guard let vid = habit.visionGroupId else { continue }
            var entry = stats[vid] ?? (0, 0)
            entry.total += 1
            if habit.completed { entry.completed += 1 }
            stats[vid] = entry
        }
        
        return stats.map { key, value in
            let rate = value.total > 0 ? Double(value.completed) / Double(value.total) : 0
            return VisionInsight(
                visionId: key,
                completionRate: rate,
                completedCount: value.completed,
                totalCount: value.total
            )
        }
    }
}

public struct VisionInsight: Equatable, Sendable {
    public let visionId: UUID
    public let completionRate: Double
    public let completedCount: Int
    public let totalCount: Int
    
    public init(visionId: UUID, completionRate: Double, completedCount: Int, totalCount: Int) {
        self.visionId = visionId
        self.completionRate = completionRate
        self.completedCount = completedCount
        self.totalCount = totalCount
    }
}

// MARK: - Auto Start Types

public struct ScheduleAutoStartRequest: Sendable, Equatable {
    public let habitId: UUID
    public let dayKey: String
    public let startAt: Date
    
    public init(habitId: UUID, dayKey: String, startAt: Date) {
        self.habitId = habitId
        self.dayKey = dayKey
        self.startAt = startAt
    }
}

// MARK: - Recurrence Metadata Types

public struct HabitRecurrenceMeta: Sendable {
    public let id: UUID
    public let frequency: FrequencyType
    public let firstDayKey: String?
    public let timesPerWeekTarget: Int?
    
    public init(id: UUID, frequency: FrequencyType, firstDayKey: String?, timesPerWeekTarget: Int? = nil) {
        self.id = id
        self.frequency = frequency
        self.firstDayKey = firstDayKey
        self.timesPerWeekTarget = timesPerWeekTarget
    }
}

public struct RecurrenceData: Sendable {
    public let metas: [HabitRecurrenceMeta]
    public let daysMap: [UUID: [Int16]]
    public let allowedDays: [UUID: Set<Int16>]
    
    public init(metas: [HabitRecurrenceMeta], daysMap: [UUID: [Int16]], allowedDays: [UUID: Set<Int16>]) {
        self.metas = metas
        self.daysMap = daysMap
        self.allowedDays = allowedDays
    }
}

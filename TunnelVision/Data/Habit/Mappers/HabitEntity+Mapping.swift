import Foundation
import SwiftData

extension HabitEntity {
    /// Converts a Domain `Habit` model to a SwiftData `HabitEntity`.
    public func update(from habit: Habit) {
        let target = habit.recurrence.timesPerWeekTarget ?? 0
        let persistedDays: Set<Int> = {
            if habit.recurrence.frequency == .weekly, habit.recurrence.days.isEmpty, target > 0 {
                return Set(1...min(6, target))
            }
            return habit.recurrence.days
        }()

        self.userId = habit.userId
        self.title = habit.title
        self.emoji = habit.emoji
        self.habitType = habit.habitType.rawValue
        self.recurrenceFrequency = habit.recurrence.frequency.rawValue
        self.recurrenceDaysJSON = (try? String(data: JSONEncoder().encode(persistedDays), encoding: .utf8)) ?? "[]"
        
        // Encode type-specific data into payloadJSON
        let encoder = JSONEncoder()
        var payloadData: Data?
        switch habit.habitType {
        case .schedule:
            payloadData = try? encoder.encode(habit.schedule)
        case .timer:
            payloadData = try? encoder.encode(habit.timer)
        case .track:
            payloadData = try? encoder.encode(habit.trackGoal)
        }
        self.payloadJSON = payloadData
        
        self.createdAt = habit.createdAt
        self.updatedAt = habit.updatedAt
    }
    
    /// Converts a SwiftData `HabitEntity` to a Domain `Habit` model.
    public func toDomain() -> Habit {
        let decoder = JSONDecoder()
        
        // Decode recurrence days
        let daysData = recurrenceDaysJSON.data(using: .utf8) ?? Data("[]".utf8)
        let days = (try? decoder.decode(Set<Int>.self, from: daysData)) ?? []
        
        let type = HabitType(rawValue: habitType) ?? .track
        
        // Decode type-specific data from payloadJSON
        var schedule: Habit.ScheduleData?
        var timer: Habit.TimerData?
        var trackGoal: Habit.TrackGoalData?
        
        if let payloadData = payloadJSON {
            switch type {
            case .schedule:
                schedule = try? decoder.decode(Habit.ScheduleData.self, from: payloadData)
            case .timer:
                timer = try? decoder.decode(Habit.TimerData.self, from: payloadData)
            case .track:
                trackGoal = try? decoder.decode(Habit.TrackGoalData.self, from: payloadData)
            }
        }
        
        return Habit(
            id: id,
            userId: userId,
            title: title,
            emoji: emoji,
            habitType: type,
            timezone: TimeZone.current.identifier, // Entity should ideally store this
            visibility: .private, // Entity should ideally store this
            visionGroupId: nil, // Entity should ideally store this
            createdAt: createdAt,
            updatedAt: updatedAt,
            schedule: schedule,
            timer: timer,
            trackGoal: trackGoal,
            recurrence: Habit.RecurrenceData(
                frequency: FrequencyType(rawValue: recurrenceFrequency) ?? .none,
                days: days,
                timesPerWeekTarget: inferredWeeklyTarget(frequencyRaw: recurrenceFrequency, days: days)
            ),
            reminders: [] // Reminders need separate handling or storage
        )
    }
}

extension Habit {
    /// Creates a new SwiftData `HabitEntity` from a Domain `Habit`.
    public func toEntity() -> HabitEntity {
        let encoder = JSONEncoder()
        
        let target = recurrence.timesPerWeekTarget ?? 0
        let persistedDays: Set<Int> = {
            if recurrence.frequency == .weekly, recurrence.days.isEmpty, target > 0 {
                return Set(1...min(6, target))
            }
            return recurrence.days
        }()
        let daysJSON = (try? String(data: encoder.encode(persistedDays), encoding: .utf8)) ?? "[]"
        
        var payloadData: Data?
        switch habitType {
        case .schedule:
            payloadData = try? encoder.encode(schedule)
        case .timer:
            payloadData = try? encoder.encode(timer)
        case .track:
            payloadData = try? encoder.encode(trackGoal)
        }
        
        return HabitEntity(
            id: id,
            userId: userId,
            title: title,
            emoji: emoji,
            habitType: habitType.rawValue,
            recurrenceFrequency: recurrence.frequency.rawValue,
            recurrenceDaysJSON: daysJSON,
            payloadJSON: payloadData,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

private func inferredWeeklyTarget(frequencyRaw: String, days: Set<Int>) -> Int? {
    guard FrequencyType(rawValue: frequencyRaw) == .weekly else { return nil }
    guard days.count > 1 else { return nil }
    let clampedCount = min(6, days.count)
    return days == Set(1...clampedCount) ? clampedCount : nil
}

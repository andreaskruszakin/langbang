//
//  Habit.swift
//  TunnelVision
//
//  Domain model representing a habit in the app.
//  Maps from PublicSchema.HabitsSelect + related tables via HabitMapper.
//

import Foundation

struct Habit: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let userId: UUID
    let title: String
    let emoji: String
    let habitType: HabitType
    let timezone: String
    let visibility: HabitVisibility
    let visionGroupId: UUID?
    let createdAt: Date
    let updatedAt: Date

    // Type-specific data (only one will be populated based on habitType)
    let schedule: ScheduleData?
    let timer: TimerData?
    let trackGoal: TrackGoalData?

    // Recurrence
    let recurrence: RecurrenceData

    // Reminders
    let reminders: [ReminderData]
}

// MARK: - Nested Types

extension Habit {

    enum HabitVisibility: String, Codable, Sendable {
        case `public`
        case `private`
    }

    struct ScheduleData: Codable, Equatable, Sendable {
        let fromTime: TimeOfDay
        let toTime: TimeOfDay
    }

    struct TimerData: Codable, Equatable, Sendable {
        let durationSeconds: Int
    }

    struct TrackGoalData: Codable, Equatable, Sendable {
        let goalValue: Int
        let goalUnit: String
    }

    struct RecurrenceData: Codable, Equatable, Sendable {
        let frequency: FrequencyType
        let days: Set<Int> // 1=Mon ... 7=Sun

        static let empty = RecurrenceData(frequency: .none, days: [])
    }

    struct ReminderData: Identifiable, Codable, Equatable, Sendable {
        let id: UUID
        let atTime: TimeOfDay
        let enabled: Bool
    }

    struct TimeOfDay: Codable, Equatable, Sendable {
        let hour: Int
        let minute: Int

        var asString: String {
            String(format: "%02d:%02d:00", hour, minute)
        }

        init(hour: Int, minute: Int) {
            self.hour = hour
            self.minute = minute
        }

        init?(from timeString: String) {
            let parts = timeString.split(separator: ":")
            guard parts.count >= 2,
                  let h = Int(parts[0]),
                  let m = Int(parts[1]) else { return nil }
            self.hour = h
            self.minute = m
        }
    }
}

// MARK: - Shared Types (reused from PublicSchema)

typealias FrequencyType = PublicSchema.FrequencyType
// Note: HabitType is defined in Core/Models/HabitModels.swift

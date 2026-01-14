//
//  HabitMapper.swift
//  TunnelVision
//
//  Translates PublicSchema habit DTOs → Habit domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum HabitMapper {

    private static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let iso8601FallbackFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    /// Maps habit DTOs to domain model.
    /// - Parameters:
    ///   - habit: Main habit row
    ///   - schedule: Schedule data (for schedule type)
    ///   - timer: Timer data (for timer type)
    ///   - trackGoal: Track goal data (for track type)
    ///   - recurrence: Recurrence settings
    ///   - recurrenceDays: Days of week for recurrence
    ///   - reminders: Reminder settings
    static func toDomain(
        _ habit: PublicSchema.HabitsSelect,
        schedule: PublicSchema.HabitScheduleSelect? = nil,
        timer: PublicSchema.HabitTimerSelect? = nil,
        trackGoal: PublicSchema.HabitTrackGoalSelect? = nil,
        recurrence: PublicSchema.HabitRecurrencesSelect? = nil,
        recurrenceDays: [PublicSchema.HabitRecurrenceDaysSelect] = [],
        reminders: [PublicSchema.HabitRemindersSelect] = []
    ) -> Habit {
        // Map schedule data
        let scheduleData: Habit.ScheduleData? = schedule.flatMap { s in
            guard let from = Habit.TimeOfDay(from: s.fromTime),
                  let to = Habit.TimeOfDay(from: s.toTime) else { return nil }
            return Habit.ScheduleData(fromTime: from, toTime: to)
        }

        // Map timer data
        let timerData: Habit.TimerData? = timer.map { t in
            Habit.TimerData(durationSeconds: Int(t.durationSeconds))
        }

        // Map track goal data
        let trackGoalData: Habit.TrackGoalData? = trackGoal.map { g in
            Habit.TrackGoalData(goalValue: Int(g.goalValue), goalUnit: g.goalUnit)
        }

        // Map recurrence
        let recurrenceData = Habit.RecurrenceData(
            frequency: recurrence?.frequency ?? .none,
            days: Set(recurrenceDays.map { Int($0.dow) })
        )

        // Map reminders
        let reminderData: [Habit.ReminderData] = reminders.compactMap { r in
            guard let time = Habit.TimeOfDay(from: r.atTime) else { return nil }
            return Habit.ReminderData(id: r.id, atTime: time, enabled: r.enabled)
        }

        // Map visibility
        let visibility: Habit.HabitVisibility = habit.visibility == "private" ? .private : .public

        // Map habit type (default to track if nil)
        // Convert from PublicSchema.HabitType to app HabitType via raw values
        let habitType: HabitType = habit.habitType.flatMap { HabitType(rawValue: $0.rawValue) } ?? .track

        return Habit(
            id: habit.id,
            userId: habit.userId,
            title: habit.title ?? "",
            emoji: habit.emoji ?? "🔥",
            habitType: habitType,
            timezone: habit.timezone ?? TimeZone.current.identifier,
            visibility: visibility,
            visionGroupId: habit.visionGroupId,
            createdAt: parseDate(habit.createdAt),
            updatedAt: parseDate(habit.updatedAt),
            schedule: scheduleData,
            timer: timerData,
            trackGoal: trackGoalData,
            recurrence: recurrenceData,
            reminders: reminderData
        )
    }

    // MARK: - Private Helpers

    private static func parseDate(_ dateString: String) -> Date {
        if let date = iso8601Formatter.date(from: dateString) {
            return date
        }
        if let date = iso8601FallbackFormatter.date(from: dateString) {
            return date
        }
        return Date()
    }
}

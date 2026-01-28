//
//  HabitMapper.swift
//  TunnelVision
//
//  Translates PublicSchema habit DTOs → Habit domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum HabitMapper {
    // Uses centralized AppFormatters from Core/Utils/DateFormatters.swift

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
            frequency: recurrence.map { SupabaseEnumMapper.toDomain($0.frequency) } ?? .none,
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

    /// Maps habit view rows to domain model.
    static func toDomain(_ row: HabitFullRow) -> Habit {
        let scheduleData: Habit.ScheduleData? = {
            guard let from = row.scheduleFromTime,
                  let to = row.scheduleToTime,
                  let fromTime = Habit.TimeOfDay(from: from),
                  let toTime = Habit.TimeOfDay(from: to) else { return nil }
            return Habit.ScheduleData(fromTime: fromTime, toTime: toTime)
        }()

        let timerData: Habit.TimerData? = row.timerDurationSeconds.map { Habit.TimerData(durationSeconds: Int($0)) }

        let trackGoalData: Habit.TrackGoalData? = {
            guard let value = row.trackGoalValue, let unit = row.trackGoalUnit else { return nil }
            return Habit.TrackGoalData(goalValue: Int(value), goalUnit: unit)
        }()

        let frequency = row.recurrenceFrequency.flatMap { FrequencyType(rawValue: $0) } ?? .none
        let days = Set((row.recurrenceDays ?? []).map { Int($0) })
        let recurrenceData = Habit.RecurrenceData(frequency: frequency, days: days)

        let reminderData: [Habit.ReminderData] = (row.reminders ?? []).compactMap { reminder in
            guard let time = Habit.TimeOfDay(from: reminder.atTime) else { return nil }
            return Habit.ReminderData(id: reminder.id, atTime: time, enabled: reminder.enabled)
        }

        let visibility: Habit.HabitVisibility = row.visibility == "private" ? .private : .public
        let habitType: HabitType = row.habitType.flatMap { HabitType(rawValue: $0) } ?? .track

        return Habit(
            id: row.id,
            userId: row.userId,
            title: row.title ?? "",
            emoji: row.emoji ?? "🔥",
            habitType: habitType,
            timezone: row.timezone ?? TimeZone.current.identifier,
            visibility: visibility,
            visionGroupId: row.visionGroupId,
            createdAt: parseDate(row.createdAt),
            updatedAt: parseDate(row.updatedAt),
            schedule: scheduleData,
            timer: timerData,
            trackGoal: trackGoalData,
            recurrence: recurrenceData,
            reminders: reminderData
        )
    }

    static func toDomain(_ row: HabitFullWithBlocksRow) -> Habit {
        let base = HabitFullRow(
            id: row.id,
            userId: row.userId,
            title: row.title,
            emoji: row.emoji,
            habitType: row.habitType,
            timezone: row.timezone,
            visibility: row.visibility,
            visionGroupId: row.visionGroupId,
            createdAt: row.createdAt,
            updatedAt: row.updatedAt,
            scheduleFromTime: row.scheduleFromTime,
            scheduleToTime: row.scheduleToTime,
            timerDurationSeconds: row.timerDurationSeconds,
            trackGoalValue: row.trackGoalValue,
            trackGoalUnit: row.trackGoalUnit,
            recurrenceFrequency: row.recurrenceFrequency,
            recurrenceDays: row.recurrenceDays,
            reminders: row.reminders
        )
        return toDomain(base)
    }

    static func toDomain(_ dto: PublicSchema.HabitScheduleSelect) -> Habit.ScheduleData? {
        guard let from = Habit.TimeOfDay(from: dto.fromTime),
              let to = Habit.TimeOfDay(from: dto.toTime) else { return nil }
        return Habit.ScheduleData(fromTime: from, toTime: to)
    }

    static func toDomain(_ dto: PublicSchema.HabitTimerSelect) -> Habit.TimerData {
        Habit.TimerData(durationSeconds: Int(dto.durationSeconds))
    }

    static func toDomain(_ dto: PublicSchema.HabitTrackGoalSelect) -> Habit.TrackGoalData {
        Habit.TrackGoalData(goalValue: Int(dto.goalValue), goalUnit: dto.goalUnit)
    }

    static func toDomain(_ dto: PublicSchema.HabitRecurrencesSelect, days: [PublicSchema.HabitRecurrenceDaysSelect] = []) -> Habit.RecurrenceData {
        Habit.RecurrenceData(
            frequency: SupabaseEnumMapper.toDomain(dto.frequency),
            days: Set(days.map { Int($0.dow) })
        )
    }

    static func toDomain(_ dto: PublicSchema.HabitRemindersSelect) -> Habit.ReminderData? {
        guard let time = Habit.TimeOfDay(from: dto.atTime) else { return nil }
        return Habit.ReminderData(id: dto.id, atTime: time, enabled: dto.enabled)
    }

    // MARK: - Private Helpers

    private static func parseDate(_ dateString: String) -> Date {
        dateString.iso8601ToDate() ?? Date()
    }
}

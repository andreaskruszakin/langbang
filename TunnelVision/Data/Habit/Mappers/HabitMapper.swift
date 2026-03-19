//
//  HabitMapper.swift
//  TunnelVision
//
//  Translates PublicSchema habit DTOs → Habit domain model.
//  No business logic—faithful translation only.
//

import Foundation
import Supabase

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
        let mappedDays = Set(recurrenceDays.map { Int($0.dow) })
        let mappedFrequency = recurrence.map { FrequencyType(rawValue: $0.frequency.rawValue) ?? .daily } ?? .none
        let recurrenceData = Habit.RecurrenceData(
            frequency: mappedFrequency,
            days: mappedDays,
            timesPerWeekTarget: timesPerWeekTarget(
                frequency: mappedFrequency,
                days: mappedDays,
                rules: recurrence?.rules
            )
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
            createdAt: habit.createdAt.iso8601ToDateOrNow(),
            updatedAt: habit.updatedAt.iso8601ToDateOrNow(),
            schedule: scheduleData,
            timer: timerData,
            trackGoal: trackGoalData,
            recurrence: recurrenceData,
            reminders: reminderData
        )
    }

    /// Maps habit view rows to domain model.
    static func toDomain(_ row: HabitFullRow, recurrenceRules: AnyJSON? = nil) -> Habit {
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
        let recurrenceData = Habit.RecurrenceData(
            frequency: frequency,
            days: days,
            timesPerWeekTarget: timesPerWeekTarget(frequency: frequency, days: days, rules: recurrenceRules)
        )

        let reminderData: [Habit.ReminderData] = (row.reminders ?? []).compactMap { reminder -> Habit.ReminderData? in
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
            createdAt: row.createdAt.iso8601ToDateOrNow(),
            updatedAt: row.updatedAt.iso8601ToDateOrNow(),
            schedule: scheduleData,
            timer: timerData,
            trackGoal: trackGoalData,
            recurrence: recurrenceData,
            reminders: reminderData
        )
    }

    static func toDomain(_ row: HabitFullWithBlocksRow, recurrenceRules: AnyJSON? = nil) -> Habit {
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
        return toDomain(base, recurrenceRules: recurrenceRules)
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
        let mappedDays = Set(days.map { Int($0.dow) })
        let mappedFrequency = FrequencyType(rawValue: dto.frequency.rawValue) ?? .daily
        return Habit.RecurrenceData(
            frequency: mappedFrequency,
            days: mappedDays,
            timesPerWeekTarget: timesPerWeekTarget(
                frequency: mappedFrequency,
                days: mappedDays,
                rules: dto.rules
            )
        )
    }

    static func toDomain(_ dto: PublicSchema.HabitRemindersSelect) -> Habit.ReminderData? {
        guard let time = Habit.TimeOfDay(from: dto.atTime) else { return nil }
        return Habit.ReminderData(id: dto.id, atTime: time, enabled: dto.enabled)
    }

    private static func timesPerWeekTarget(
        frequency: FrequencyType,
        days: Set<Int>,
        rules: AnyJSON?
    ) -> Int? {
        if let rules, let target = parseTimesPerWeekTarget(from: rules) {
            return target
        }

        if frequency == .weekly, isSyntheticWeeklyTargetDays(days) {
            return min(6, days.count)
        }

        return nil
    }

    /// Detects the synthetic encoding used for "frequency per week":
    /// weekly frequency + contiguous prefix days (e.g. [1,2,3] = 3x/week).
    private static func isSyntheticWeeklyTargetDays(_ days: Set<Int>) -> Bool {
        guard days.count > 1 else { return false }
        let clampedCount = min(6, days.count)
        return days == Set(1...clampedCount)
    }

    private static func parseTimesPerWeekTarget(from rules: AnyJSON) -> Int? {
        if let dto: RecurrenceRulesDTO = AnyJSONMapper.map(rules),
           let target = normalizedTarget(dto.timesPerWeekTarget) {
            return target
        }

        if let object = rules.value as? [String: Any] {
            if let target = normalizedTarget(object["times_per_week_target"]) {
                return target
            }
            if let target = normalizedTarget(object["timesPerWeekTarget"]) {
                return target
            }
        }

        if JSONSerialization.isValidJSONObject(rules.value),
           let data = try? JSONSerialization.data(withJSONObject: rules.value),
           let dto = try? JSONDecoder().decode(RecurrenceRulesDTO.self, from: data),
           let target = normalizedTarget(dto.timesPerWeekTarget) {
            return target
        }

        return nil
    }

    private static func normalizedTarget(_ raw: Any?) -> Int? {
        switch raw {
        case let value as Int:
            return normalizedTarget(value)
        case let value as NSNumber:
            return normalizedTarget(value.intValue)
        case let value as String:
            return normalizedTarget(Int(value))
        default:
            return nil
        }
    }

    private static func normalizedTarget(_ raw: Int?) -> Int? {
        guard let raw, raw > 0 else { return nil }
        return min(6, raw)
    }

    private struct RecurrenceRulesDTO: Codable, Sendable {
        let timesPerWeekTarget: Int?

        enum CodingKeys: String, CodingKey {
            case timesPerWeekTarget = "times_per_week_target"
        }
    }
}

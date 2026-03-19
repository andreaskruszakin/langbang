import Foundation

// MARK: - Protocol

public protocol HabitFeedMappingProtocol {
    /// Maps raw feed rows to HabitInstance models.
    /// - Parameters:
    ///   - rows: Raw feed rows from the query service
    ///   - habits: Pre-fetched habits (avoids N+1 queries)
    ///   - selectedDate: The date being loaded
    ///   - allowedDays: Recurrence data per habit
    ///   - autoStartHandler: Callback for schedule auto-start requests
    func mapRowsToInstances(
        _ rows: [HabitOccurrenceRow],
        habits: [Habit],
        buddiesByHabit: [UUID: HabitFriend],
        selectedDate: Date,
        allowedDays: [UUID: Set<Int16>],
        shieldRepository: ShieldRepositoryProtocol,
        autoStartHandler: @escaping ([ScheduleAutoStartRequest]) async -> Void
    ) async -> [HabitInstance]
}

// MARK: - Mapper

public struct HabitFeedMapper: Sendable {

    public init() {}

    public func mapRowsToInstances(
        _ rows: [HabitOccurrenceRow],
        habits: [Habit],
        buddiesByHabit: [UUID: HabitFriend],
        selectedDate: Date,
        allowedDays: [UUID: Set<Int16>],
        shieldRepository: ShieldRepositoryProtocol,
        autoStartHandler: @escaping ([ScheduleAutoStartRequest]) async -> Void
    ) async -> [HabitInstance] {
        guard !rows.isEmpty else { return [] }
        
        // Build lookup dictionaries from pre-fetched habits (no N+1 queries)
        let habitById = Dictionary(habits.map { ($0.id, $0) }, uniquingKeysWith: { h1, h2 in
            return h1.updatedAt > h2.updatedAt ? h1 : h2
        })
        let goals = buildTrackGoalsMap(from: habitById)
        let timers = buildTimersMap(from: habitById)
        let schedules = buildScheduleWindowsMap(from: habitById)
        let visionGroups = buildVisionGroupMap(from: habitById)

        let isViewingToday = Date.tv_calendar.isDateInToday(selectedDate)
        var autoStartRequests: [ScheduleAutoStartRequest] = []
        
        let evaluator = HabitProgressEvaluator(shieldRepository: shieldRepository)

        let mapped = rows.map { r -> HabitInstance in
            let type = HabitType(rawValue: r.habitType ?? "") ?? .schedule
            let name = (r.title?.isEmpty == false ? r.title! : "")
            let emoji = r.emoji ?? ""
            let timezone = TimeZone(identifier: r.timezone ?? "") ?? TimeZone.current
            let isCompleted = r.completed ?? false
            let isSkipped = r.isSkipped ?? false
            let dayStart = AppFormatters.localDayStart(for: selectedDate, timezone: timezone)
            let visionGroupId = visionGroups[r.habitId] ?? nil

            let input = HabitProgressEvaluationInput(
                habitId: r.habitId,
                type: type,
                dayKey: r.dayKey,
                value: r.value,
                unit: r.unit,
                startAt: r.startAt,
                endAt: r.endAt,
                completed: isCompleted,
                isSkipped: isSkipped
            )
            
            let evaluation = evaluator.evaluate(
                input: input,
                goal: goals[r.habitId],
                timerDuration: timers[r.habitId],
                scheduleWindow: schedules[r.habitId],
                dayStart: dayStart,
                isViewingToday: isViewingToday
            )
            
            if let req = evaluation.autoStartRequest {
                autoStartRequests.append(req)
            }

            let recurrence = allowedDays[r.habitId].map { Set($0.map(Int.init)) } ?? []
            let weeklyTarget = habitById[r.habitId]?.recurrence.timesPerWeekTarget
            var instance = HabitInstance(
                id: r.habitId,
                occurrenceDayKey: r.dayKey,
                visionGroupId: visionGroupId,
                name: name,
                emoji: emoji,
                type: type,
                startAt: evaluation.effectiveStartAt,
                endAt: evaluation.effectiveEndAt,
                progress: evaluation.progress,
                completed: isCompleted,
                skipped: isSkipped,
                friends: buddiesByHabit[r.habitId].map { [$0] } ?? [],
                hasBeenStarted: evaluation.hasBeenStarted,
                recurrenceDays: recurrence,
                weeklyTargetPerWeek: weeklyTarget
            )
            instance.trackGoalUnit = goals[r.habitId]?.unit
            instance.occurrenceUpdatedAt = r.updatedAt
            instance.progressUpdatedAt = r.progressUpdatedAt
            return instance
        }.sorted { (a, b) in
            switch (a.startAt, b.startAt) {
            case let (x?, y?):
                // Primary sort by start time
                if x != y { return x < y }
                // Secondary sort by name for stable ordering when times are equal
                if a.name != b.name { return a.name < b.name }
                // Tertiary sort by ID as final tiebreaker
                return a.id.uuidString < b.id.uuidString
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                // Both nil - sort by name, then ID
                if a.name != b.name { return a.name < b.name }
                return a.id.uuidString < b.id.uuidString
            }
        }

        if !autoStartRequests.isEmpty {
            await autoStartHandler(autoStartRequests)
        }

        return mapped
    }

    // MARK: - Build lookup maps from pre-fetched habits (no network calls)

    private func buildTrackGoalsMap(from habitById: [UUID: Habit]) -> [UUID: TrackGoalSummary] {
        var result: [UUID: TrackGoalSummary] = [:]
        for (id, habit) in habitById {
            guard habit.habitType == .track else { continue }
            let goal = habit.trackGoal?.goalValue ?? 1
            let unit = habit.trackGoal?.goalUnit
            result[id] = TrackGoalSummary(value: goal, unit: unit)
        }
        return result
    }

    private func buildTimersMap(from habitById: [UUID: Habit]) -> [UUID: Int] {
        var result: [UUID: Int] = [:]
        for (id, habit) in habitById {
            guard habit.habitType == .timer else { continue }
            result[id] = habit.timer?.durationSeconds ?? 0
        }
        return result
    }

    private func buildScheduleWindowsMap(from habitById: [UUID: Habit]) -> [UUID: ScheduleWindow] {
        var result: [UUID: ScheduleWindow] = [:]
        for (id, habit) in habitById {
            guard habit.habitType == .schedule,
                  let schedule = habit.schedule,
                  let from = AppFormatters.secondsSinceMidnight(schedule.fromTime.asString),
                  let to = AppFormatters.secondsSinceMidnight(schedule.toTime.asString) else { continue }
            result[id] = ScheduleWindow(fromSeconds: from, toSeconds: to)
        }
        return result
    }

    private func buildVisionGroupMap(from habitById: [UUID: Habit]) -> [UUID: UUID?] {
        var result: [UUID: UUID?] = [:]
        for (id, habit) in habitById {
            result[id] = habit.visionGroupId
        }
        return result
    }
}

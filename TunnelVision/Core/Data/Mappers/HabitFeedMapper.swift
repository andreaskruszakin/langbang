import Foundation

// MARK: - Protocol

public protocol HabitFeedMappingServiceType {
    /// Maps raw feed rows to HabitInstance models.
    /// - Parameters:
    ///   - rows: Raw feed rows from the query service
    ///   - habits: Pre-fetched habits (avoids N+1 queries)
    ///   - selectedDate: The date being loaded
    ///   - allowedDays: Recurrence data per habit
    ///   - autoStartHandler: Callback for schedule auto-start requests
    func mapRowsToInstances(
        _ rows: [HabitFeedRow],
        habits: [Habit],
        selectedDate: Date,
        allowedDays: [UUID: Set<Int16>],
        shieldRepository: ShieldRepository,
        autoStartHandler: @escaping ([ScheduleAutoStartRequest]) async -> Void
    ) async -> [HabitInstance]
}

// MARK: - Feed row data

public struct HabitFeedRow: Sendable {
    public let habit_id: UUID
    public let user_id: UUID
    public let title: String?
    public let emoji: String?
    public let habit_type: String?
    public let timezone: String?
    public let day_key: String
    public let start_at: Date?
    public let end_at: Date?
    public let updated_at: Date?
    public let progress_updated_at: Date?
    public let value: Double?
    public let unit: String?
    public let completed: Bool?
    public let is_skipped: Bool?
    public let completed_at: Date?
    
    public init(habit_id: UUID, user_id: UUID, title: String?, emoji: String?, habit_type: String?, timezone: String?, day_key: String, start_at: Date?, end_at: Date?, updated_at: Date?, progress_updated_at: Date?, value: Double?, unit: String?, completed: Bool?, is_skipped: Bool?, completed_at: Date?) {
        self.habit_id = habit_id
        self.user_id = user_id
        self.title = title
        self.emoji = emoji
        self.habit_type = habit_type
        self.timezone = timezone
        self.day_key = day_key
        self.start_at = start_at
        self.end_at = end_at
        self.updated_at = updated_at
        self.progress_updated_at = progress_updated_at
        self.value = value
        self.unit = unit
        self.completed = completed
        self.is_skipped = is_skipped
        self.completed_at = completed_at
    }
}

// MARK: - Mapper

public struct HabitFeedMapper: Sendable {

    public init() {}

    public func mapRowsToInstances(
        _ rows: [HabitFeedRow],
        habits: [Habit],
        selectedDate: Date,
        allowedDays: [UUID: Set<Int16>],
        shieldRepository: ShieldRepository,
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
            let type = HabitType(rawValue: r.habit_type ?? "") ?? .schedule
            let name = (r.title?.isEmpty == false ? r.title! : "")
            let emoji = r.emoji ?? ""
            let timezone = TimeZone(identifier: r.timezone ?? "") ?? TimeZone.current
            let isCompleted = r.completed ?? false
            let isSkipped = r.is_skipped ?? false
            let dayStart = AppFormatters.localDayStart(for: selectedDate, timezone: timezone)
            let visionGroupId = visionGroups[r.habit_id] ?? nil

            let input = HabitProgressEvaluationInput(
                habitId: r.habit_id,
                type: type,
                dayKey: r.day_key,
                value: r.value,
                unit: r.unit,
                startAt: r.start_at,
                endAt: r.end_at,
                completed: isCompleted,
                isSkipped: isSkipped
            )
            
            let evaluation = evaluator.evaluate(
                input: input,
                goal: goals[r.habit_id],
                timerDuration: timers[r.habit_id],
                scheduleWindow: schedules[r.habit_id],
                dayStart: dayStart,
                isViewingToday: isViewingToday
            )
            
            if let req = evaluation.autoStartRequest {
                autoStartRequests.append(req)
            }

            let recurrence = allowedDays[r.habit_id].map { Set($0.map(Int.init)) } ?? []
            var instance = HabitInstance(
                id: r.habit_id,
                visionGroupId: visionGroupId,
                name: name,
                emoji: emoji,
                type: type,
                startAt: evaluation.effectiveStartAt,
                endAt: evaluation.effectiveEndAt,
                progress: evaluation.progress,
                completed: isCompleted,
                skipped: isSkipped,
                friends: [],
                hasBeenStarted: evaluation.hasBeenStarted,
                recurrenceDays: recurrence
            )
            instance.trackGoalUnit = goals[r.habit_id]?.unit
            instance.occurrenceUpdatedAt = r.updated_at
            instance.progressUpdatedAt = r.progress_updated_at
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

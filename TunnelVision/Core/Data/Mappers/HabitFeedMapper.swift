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

public struct TrackGoalSummary: Sendable {
    public let value: Int
    public let unit: String?
}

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
        let habitById = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })
        let goals = buildTrackGoalsMap(from: habitById)
        let timers = buildTimersMap(from: habitById)
        let schedules = buildScheduleWindowsMap(from: habitById)
        let visionGroups = buildVisionGroupMap(from: habitById)

        let isViewingToday = Date.tv_calendar.isDateInToday(selectedDate)
        var autoStartRequests: [ScheduleAutoStartRequest] = []

        let mapped = rows.map { r -> HabitInstance in
            let type = HabitType(rawValue: r.habit_type ?? "") ?? .schedule
            let name = (r.title?.isEmpty == false ? r.title! : "")
            let emoji = r.emoji ?? ""
            let timezone = TimeZone(identifier: r.timezone ?? "") ?? TimeZone.current
            var startAt = r.start_at
            var endAt = r.end_at
            var hasBeenStarted = false
            let isCompleted = r.completed ?? false
            let isSkipped = r.is_skipped ?? false
            let dayStart = HabitDateFormatter.localDayStart(for: selectedDate, timezone: timezone)
            let visionGroupId = visionGroups[r.habit_id] ?? nil

            let progress: HabitProgress = computeProgress(
                type: type,
                row: r,
                goals: goals,
                timers: timers,
                schedules: schedules,
                dayStart: dayStart,
                isCompleted: isCompleted,
                isViewingToday: isViewingToday,
                shieldRepository: shieldRepository,
                startAt: &startAt,
                endAt: &endAt,
                hasBeenStarted: &hasBeenStarted,
                autoStartRequests: &autoStartRequests
            )

            let recurrence = allowedDays[r.habit_id].map { Set($0.map(Int.init)) } ?? []
            var instance = HabitInstance(
                id: r.habit_id,
                visionGroupId: visionGroupId,
                name: name,
                emoji: emoji,
                type: type,
                startAt: startAt,
                endAt: endAt,
                progress: progress,
                completed: isCompleted,
                skipped: isSkipped,
                friends: [],
                hasBeenStarted: hasBeenStarted,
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

    // MARK: - Progress computation

    struct ScheduleWindow { let fromSeconds: Int; let toSeconds: Int }

    private func computeProgress(
        type: HabitType,
        row: HabitFeedRow,
        goals: [UUID: TrackGoalSummary],
        timers: [UUID: Int],
        schedules: [UUID: ScheduleWindow],
        dayStart: Date?,
        isCompleted: Bool,
        isViewingToday: Bool,
        shieldRepository: ShieldRepository,
        startAt: inout Date?,
        endAt: inout Date?,
        hasBeenStarted: inout Bool,
        autoStartRequests: inout [ScheduleAutoStartRequest]
    ) -> HabitProgress {
        
        // Use Resolver to derive canonical started state (handles local resets)
        let resolver = TimerStateResolver(shieldRepository: shieldRepository)
        // Create a temporary instance for resolver
        let tempInstance = HabitInstance(
            id: row.habit_id,
            visionGroupId: nil,
            name: "",
            emoji: "",
            type: type,
            startAt: row.start_at,
            endAt: row.end_at,
            progress: .reps(done: 0, total: 1), // Dummy progress
            completed: isCompleted,
            skipped: row.is_skipped ?? false,
            friends: [],
            hasBeenStarted: row.start_at != nil,
            recurrenceDays: []
        )
        let wasReset = shieldRepository.wasResetToday(habitId: row.habit_id, dayKey: row.day_key)
        let resolvedState = resolver.resolve(instance: tempInstance, dayKey: row.day_key, wasResetToday: wasReset)
        let canonicalStarted = resolvedState.isActive || (isCompleted && row.start_at != nil)
        
        switch type {
        case .track:
            let total = goals[row.habit_id]?.value ?? 1
            let done = Int((row.value ?? 0).rounded())
            return .reps(done: max(0, min(total, done)), total: total)
        case .timer:
            let total = timers[row.habit_id] ?? 0
            let rawValue = row.value ?? 0
            let progressed: Int
            if row.unit == "percent" {
                progressed = Int((rawValue / 100.0) * Double(total))
            } else {
                progressed = Int(rawValue.rounded())
            }
            let remaining = max(0, total - progressed)
            hasBeenStarted = canonicalStarted
            return .time(total: TimeInterval(total), remaining: TimeInterval(remaining))
        case .schedule:
            guard let window = schedules[row.habit_id], let dayMidnight = dayStart else {
                let done = isCompleted ? 1 : 0
                return .reps(done: done, total: 1)
            }
            let scheduledStartDate = dayMidnight.addingTimeInterval(TimeInterval(window.fromSeconds))
            var scheduledEndDate = dayMidnight.addingTimeInterval(TimeInterval(window.toSeconds))
            // If end time is before start time, it spans midnight → add 24 hours
            if scheduledEndDate <= scheduledStartDate {
                scheduledEndDate = scheduledEndDate.addingTimeInterval(86400) // 24 hours
            }
            let plannedDuration = scheduledEndDate.timeIntervalSince(scheduledStartDate)
            
            // Check if habit was started early (before scheduled start)
            // If so, use the actual start time for duration calculation
            let actualStartDate: Date
            let wasActuallyStarted: Bool
            let isLateStart: Bool
            
            // Use canonicalStarted instead of row.start_at check
            if canonicalStarted, let occurrenceStart = row.start_at {
                wasActuallyStarted = true
                if occurrenceStart < scheduledStartDate {
                    // Early start: use actual start time, extend total duration
                    actualStartDate = occurrenceStart
                    startAt = occurrenceStart
                    isLateStart = false
                } else if occurrenceStart > scheduledEndDate {
                    // LATE START (after schedule ended): use occurrence start + planned duration
                    // This supports make-up sessions for undone/reset habits
                    actualStartDate = occurrenceStart
                    startAt = occurrenceStart
                    isLateStart = true
                } else {
                    // Started within schedule window: anchor to scheduled start time
                    // This keeps the window fixed even if the user starts late.
                    actualStartDate = scheduledStartDate
                    startAt = scheduledStartDate
                    isLateStart = false
                }
            } else {
                // Not started yet: use scheduled start time for duration calculation
                // Set startAt to scheduled time for display purposes (countdown, time range)
                actualStartDate = scheduledStartDate
                if startAt == nil {
                    startAt = scheduledStartDate
                }
                wasActuallyStarted = false
                isLateStart = false
            }
            hasBeenStarted = wasActuallyStarted
            
            // Determine effective end date
            // For late starts, use actualStart + planned duration (not scheduled end)
            // For normal/early starts, use scheduled end (extended if early)
            let effectiveEndDate: Date
            if isLateStart {
                // Late start: end = actual start + planned duration
                effectiveEndDate = actualStartDate.addingTimeInterval(plannedDuration)
            } else {
                // Normal/early: use scheduled end
                effectiveEndDate = scheduledEndDate
            }
            
            // Auto-start the occurrence if we're within the schedule window
            if isViewingToday && !isCompleted && row.start_at == nil {
                let now = Date()
                if now >= scheduledStartDate && now < scheduledEndDate {
                    autoStartRequests.append(.init(habitId: row.habit_id, dayKey: row.day_key, startAt: scheduledStartDate))
                }
            }
            
            // Total duration: from actual start to effective end
            let total = effectiveEndDate.timeIntervalSince(actualStartDate)
            let now = Date()
            let remaining: TimeInterval
            if now < actualStartDate { remaining = total }
            else if now >= effectiveEndDate { remaining = 0 }
            else { remaining = effectiveEndDate.timeIntervalSince(now) }
            if endAt == nil { endAt = effectiveEndDate }
            return .time(total: total, remaining: remaining)
        }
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
                  let from = HabitDateFormatter.secondsSinceMidnight(schedule.fromTime.asString),
                  let to = HabitDateFormatter.secondsSinceMidnight(schedule.toTime.asString) else { continue }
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

import Foundation

// MARK: - Protocol

public protocol HabitFeedQueryServiceType: Sendable {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    func clearCaches() async
}

// MARK: - Implementation

public final class HabitFeedQueryService: HabitFeedQueryServiceType {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let calendar = Date.tv_calendar
    private let recurrenceService: HabitRecurrenceMetaServiceType
    private let autoStartService: HabitScheduleAutoStartServiceType
    private let mapper: HabitFeedMapper
    private let shieldRepository: ShieldRepository

    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        autoStartService: HabitScheduleAutoStartServiceType,
        mapper: HabitFeedMapper,
        shieldRepository: ShieldRepository
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.recurrenceService = HabitRecurrenceMetaService(habitRepository: habitRepository)
        self.autoStartService = autoStartService
        self.mapper = mapper
        self.shieldRepository = shieldRepository
    }

    // MARK: - Public

    public func clearCaches() async {
        await recurrenceService.clearCache()
        HabitLogger.debug("HabitFeedQueryService: cleared all caches")
    }

    public func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }

        #if DEBUG
        let t0 = CFAbsoluteTimeGetCurrent()
        #endif
        let weekWindow = computeWeekWindow(for: date)
        #if DEBUG
        let tWindow = CFAbsoluteTimeGetCurrent()
        #endif
        
        // ⚡ CRITICAL FIX: Don't block UI on occurrence creation
        // Query existing data first, create missing occurrences in background
        // This reduces cold start from ~8s to ~200ms
        
        let queryResult = try await queryInProgressRows(userId: userId, fromDayKey: weekWindow.fromKey, toDayKey: weekWindow.toKey)
        var rows = queryResult.rows
        let habits = queryResult.habits
        #if DEBUG
        let tQuery = CFAbsoluteTimeGetCurrent()
        #endif
        HabitLogger.debug("queryInProgressRows: \(rows.count) rows, \(habits.count) habits")
        
        // Background: ensure occurrences for habits without data
        // Fire-and-forget - don't block the UI render
        ensureOccurrencesInBackground(
            habits: habits,
            existingRows: rows,
            weekWindow: weekWindow
        )
        #if DEBUG
        let tEnsure = CFAbsoluteTimeGetCurrent()
        #endif

        rows = deduplicateRows(rows)

        if rows.isEmpty {
            HabitLogger.debug("No rows - fallback to direct habit fetch")
            rows = buildFallbackRows(habits: habits, selectedDate: date)
        }
        #if DEBUG
        let tFallback = CFAbsoluteTimeGetCurrent()
        #endif

        let recurrenceData: RecurrenceData
        do {
            recurrenceData = try await recurrenceService.getOrFetch(userId: userId)
        } catch {
            #if DEBUG
            print("⚠️ [HabitFeedQueryService] Recurrence fetch failed, using local fallback: \(error)")
            #endif
            recurrenceData = fallbackRecurrenceData(from: habits)
        }
        #if DEBUG
        let tRecurrence = CFAbsoluteTimeGetCurrent()
        #endif
        rows = filterRowsByRecurrence(rows, recurrenceData: recurrenceData)

        let dayProgress = mapDayProgress(rows: rows, dayKeys: weekWindow.dayKeys)
        var window: [String: Double] = [:]
        for progress in dayProgress { window[progress.dayKey] = progress.fraction }

        let selectedKey = DayKeyUtils.dayKey(date)
        let dayRows = rows.filter { $0.day_key == selectedKey }
        let feedRows = dayRows.map { toFeedRow($0) }
        
        // Pass pre-fetched habits to avoid N+1 queries in mapper
        let instances = await mapper.mapRowsToInstances(
            feedRows,
            habits: habits,
            selectedDate: date,
            allowedDays: recurrenceData.allowedDays,
            shieldRepository: shieldRepository,
            autoStartHandler: { [autoStartService] reqs in
                await autoStartService.scheduleAutoStart(reqs)
            }
        )
        #if DEBUG
        let tMap = CFAbsoluteTimeGetCurrent()
        #endif

        let isToday = Date.tv_calendar.isDateInToday(date)
        let (now, upcoming, completed, skipped) = classifyInstances(instances, isToday: isToday)

        let bundle = HabitDayBundle(dateKey: selectedKey, now: now, upcoming: upcoming, completed: completed, skipped: skipped, windowStats: window)
        #if DEBUG
        let tEnd = CFAbsoluteTimeGetCurrent()
        let fmt = { (t: Double) in String(format: "%.2fms", t * 1000) }
        HabitLogger.debug(
            "HabitFeedQueryService timings: window=\(fmt(tWindow - t0)) ensure=\(fmt(tEnsure - tWindow)) " +
            "query=\(fmt(tQuery - tEnsure)) fallback=\(fmt(tFallback - tQuery)) " +
            "recurrence=\(fmt(tRecurrence - tFallback)) map=\(fmt(tMap - tRecurrence)) total=\(fmt(tEnd - t0))"
        )
        #endif
        return (bundle, dayProgress)
    }

    // MARK: - Week window

    private struct WeekWindow {
        let startOfWeek: Date; let endOfWeek: Date; let fromKey: String; let toKey: String; let dayKeys: [String]
    }

    private func computeWeekWindow(for date: Date) -> WeekWindow {
        var cal = calendar; cal.firstWeekday = 2
        let start = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)) ?? date.tv_midnightUTC()
        let end = cal.date(byAdding: .day, value: 6, to: start) ?? date
        let dayKeys: [String] = (0..<7).compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: offset, to: start) else { return nil }
            return DayKeyUtils.dayKey(d)
        }
        return WeekWindow(startOfWeek: start, endOfWeek: end, fromKey: DayKeyUtils.dayKey(start), toKey: DayKeyUtils.dayKey(end), dayKeys: dayKeys)
    }

    // MARK: - Background Occurrence Creation (Non-Blocking)
    
    private func ensureOccurrencesInBackground(
        habits: [Habit],
        existingRows: [InProgressRow],
        weekWindow: WeekWindow
    ) {
        let habitsNeedingOccurrences = findHabitsNeedingOccurrences(
            habits: habits,
            existingRows: existingRows,
            dayKeys: weekWindow.dayKeys
        )
        
        if !habitsNeedingOccurrences.isEmpty {
            Task(priority: .utility) { [weak self] in
                guard let self else { return }
                await self.ensureOccurrencesForHabits(
                    startDate: weekWindow.startOfWeek,
                    endDate: weekWindow.endOfWeek
                )
            }
        }
    }
    
    /// Finds habits that need occurrences created for the given day keys.
    /// Used to determine what background work is needed without blocking UI.
    private func findHabitsNeedingOccurrences(
        habits: [Habit],
        existingRows: [InProgressRow],
        dayKeys: [String]
    ) -> Set<UUID> {
        // Build set of (habitId, dayKey) pairs that already have occurrences
        var existingPairs = Set<String>()
        for row in existingRows {
            existingPairs.insert("\(row.habit_id)|\(row.day_key)")
        }
        
        // Find habits missing occurrences for any day in the window
        var needsCreation = Set<UUID>()
        for habit in habits {
            for dayKey in dayKeys {
                let pairKey = "\(habit.id)|\(dayKey)"
                if !existingPairs.contains(pairKey) {
                    needsCreation.insert(habit.id)
                    break // Only need to mark the habit once
                }
            }
        }
        
        return needsCreation
    }
    
    /// Ensures occurrences exist for the given date window using a single RPC call.
    /// Runs in the background and avoids per-habit inserts.
    private func ensureOccurrencesForHabits(
        startDate: Date,
        endDate: Date
    ) async {
        do {
            #if DEBUG
            print("🔄 [Background] Ensuring occurrences via RPC: \(startDate) → \(endDate)")
            #endif
            _ = try await habitRepository.ensureOccurrences(startDate: startDate, endDate: endDate)
            #if DEBUG
            print("✅ [Background] Occurrence batch ensure complete")
            #endif
        } catch {
            #if DEBUG
            print("⚠️ [Background] Occurrence batch ensure failed: \(error.localizedDescription)")
            #endif
        }
    }

    // MARK: - Querying

    /// Query result containing both rows and the original habits (to avoid re-fetching)
    private struct QueryResult {
        let rows: [InProgressRow]
        let habits: [Habit]
    }
    
    private func queryInProgressRows(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> QueryResult {
        async let habitsTask = self.habitRepository.fetchHabits(userId: userId)
        async let occsTask = self.habitRepository.fetchHabitOccurrences(userId: userId, fromDayKey: fromDayKey, toDayKey: toDayKey)
        
        let (habits, occs) = try await (habitsTask, occsTask)
        
        // Deduplicate habits by ID, keeping the most recently updated one
        // This handles edge cases where the database has duplicate habit records
        let deduplicatedHabits = Dictionary(habits.map { ($0.id, $0) }, uniquingKeysWith: { habit1, habit2 in
            // Keep the habit with the most recent updatedAt timestamp
            return habit1.updatedAt > habit2.updatedAt ? habit1 : habit2
        })
        let habitMap = deduplicatedHabits

        let rows = occs.compactMap { occ -> InProgressRow? in
            guard let habit = habitMap[occ.habitId] else { return nil }
            return InProgressRow(
                habit_id: habit.id,
                user_id: habit.userId,
                title: habit.title,
                emoji: habit.emoji,
                habit_type: habit.habitType.rawValue,
                timezone: habit.timezone,
                day_key: occ.dayKey,
                start_at: occ.startAt,
                end_at: occ.endAt,
                updated_at: occ.updatedAt,
                progress_updated_at: occ.progress?.updatedAt,
                value: occ.progress?.value,
                unit: occ.progress?.unit.rawValue,
                completed: occ.progress?.completed,
                is_skipped: occ.progress?.isSkipped,
                completed_at: occ.progress?.completedAt
            )
        }
        
        // Return deduplicated habits for downstream use
        return QueryResult(rows: rows, habits: Array(deduplicatedHabits.values))
    }

    private func buildFallbackRows(habits: [Habit], selectedDate: Date) -> [InProgressRow] {
        let dayKey = DayKeyUtils.dayKey(selectedDate)
        return habits.map { h in
            InProgressRow(
                habit_id: h.id,
                user_id: h.userId,
                title: h.title,
                emoji: h.emoji,
                habit_type: h.habitType.rawValue,
                timezone: h.timezone,
                day_key: dayKey,
                start_at: nil,
                end_at: nil,
                updated_at: nil,
                progress_updated_at: nil,
                value: nil,
                unit: nil,
                completed: false,
                is_skipped: false,
                completed_at: nil
            )
        }
    }

    // MARK: - Deduplication & filtering

    private func deduplicateRows(_ rows: [InProgressRow]) -> [InProgressRow] {
        var seen: [String: InProgressRow] = [:]
        for row in rows {
            let key = "\(row.habit_id)_\(row.day_key)"
            if let existing = seen[key] {
                let existingHasData = existing.value != nil || existing.completed == true
                let newHasData = row.value != nil || row.completed == true
                if newHasData && !existingHasData { seen[key] = row }
            } else { seen[key] = row }
        }
        return Array(seen.values)
    }

    private func filterRowsByRecurrence(_ rows: [InProgressRow], recurrenceData: RecurrenceData) -> [InProgressRow] {
        guard !rows.isEmpty, !recurrenceData.metas.isEmpty else { return rows }
        var weekdayByKey: [String: Int16] = [:]
        func weekday(for key: String) -> Int16? {
            if let cached = weekdayByKey[key] { return cached }
            guard let value = recurrenceService.weekdayForDayKey(key) else { return nil }
            weekdayByKey[key] = value; return value
        }
        // Deduplicate metas by habit ID, keeping the first occurrence
        // This handles edge cases where recurrence data has duplicates
        let metaByHabit = Dictionary(recurrenceData.metas.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return rows.filter { row in
            guard let meta = metaByHabit[row.habit_id] else { return true }
            if let minKey = meta.firstDayKey, row.day_key < minKey { return false }
            guard let weekday = weekday(for: row.day_key) else { return true }
            guard let allowed = recurrenceData.allowedDays[row.habit_id], !allowed.isEmpty else { return true }
            return allowed.contains(weekday)
        }
    }

    private func fallbackRecurrenceData(from habits: [Habit]) -> RecurrenceData {
        guard habits.isEmpty == false else {
            return RecurrenceData(metas: [], daysMap: [:], allowedDays: [:])
        }

        let metas = habits.map { habit in
            HabitRecurrenceMeta(
                id: habit.id,
                frequency: habit.recurrence.frequency,
                firstDayKey: habit.createdAt.tv_dayKey()
            )
        }

        var daysMap: [UUID: [Int16]] = [:]
        for habit in habits {
            let days = habit.recurrence.days.sorted().map(Int16.init)
            daysMap[habit.id] = days
        }

        var allowedDays: [UUID: Set<Int16>] = [:]
        for meta in metas {
            let explicit = daysMap[meta.id] ?? []
            let days = explicit.isEmpty ? recurrenceService.defaultDays(for: meta.frequency) : explicit
            allowedDays[meta.id] = Set(days)
        }

        return RecurrenceData(metas: metas, daysMap: daysMap, allowedDays: allowedDays)
    }

    private func mapDayProgress(rows: [InProgressRow], dayKeys: [String]) -> [DayProgress] {
        let grouped = Dictionary(grouping: rows, by: { $0.day_key })
        return dayKeys.map { key in
            let items = grouped[key] ?? []
            return DayProgress(dayKey: key, total: items.count, completed: items.filter { $0.completed ?? false }.count)
        }
    }

    private func toFeedRow(_ r: InProgressRow) -> HabitFeedRow {
        HabitFeedRow(habit_id: r.habit_id, user_id: r.user_id, title: r.title, emoji: r.emoji, habit_type: r.habit_type, timezone: r.timezone, day_key: r.day_key, start_at: r.start_at, end_at: r.end_at, updated_at: r.updated_at, progress_updated_at: r.progress_updated_at, value: r.value, unit: r.unit, completed: r.completed, is_skipped: r.is_skipped, completed_at: r.completed_at)
    }

    private func classifyInstances(_ instances: [HabitInstance], isToday: Bool) -> (now: [HabitInstance], upcoming: [HabitInstance], completed: [HabitInstance], skipped: [HabitInstance]) {
        // First separate skipped and completed from in-progress
        let skipped = instances.filter { $0.skipped }
        let completed = instances.filter { $0.completed && !$0.skipped }
        let inProgress = instances.filter { !$0.completed && !$0.skipped }
        
        if isToday {
            let now = Date()
            // Active = not completed/skipped AND (track habit OR timer/schedule that has been started)
            let active = inProgress.filter { instance in
                switch instance.type {
                case .track:
                    return true  // Track habits are always "now"
                case .timer:
                    // Timer is "now" only if user has actually started it
                    return instance.hasBeenStarted
                case .schedule:
                    // Schedule is "now" if user started it OR we're inside the schedule window.
                    return instance.hasBeenStarted || isScheduleWindowActive(instance, now: now)
                }
            }
            let upcoming = inProgress.filter { !active.contains($0) }
            return (active, upcoming, completed, skipped)
        } else {
            // Keep carryover sessions (started timer/schedule that still have time remaining).
            let now = Date()
            let carryover = inProgress.filter { isActiveCarryover($0, now: now) }
            if carryover.isEmpty {
                return ([], inProgress, completed, skipped)
            }
            let upcoming = inProgress.filter { !carryover.contains($0) }
            return (carryover, upcoming, completed, skipped)
        }
    }

    private func isActiveCarryover(_ instance: HabitInstance, now: Date) -> Bool {
        guard instance.hasBeenStarted else { return false }
        switch instance.type {
        case .schedule:
            if let endAt = instance.endAt { return endAt > now }
            if let startAt = instance.startAt, case .time(let total, _) = instance.progress {
                return startAt.addingTimeInterval(total) > now
            }
            return false
        case .timer:
            guard let startAt = instance.startAt else { return false }
            if case .time(let total, _) = instance.progress {
                return startAt.addingTimeInterval(total) > now
            }
            return false
        case .track:
            return false
        }
    }

    private func isScheduleWindowActive(_ instance: HabitInstance, now: Date) -> Bool {
        guard instance.type == .schedule else { return false }
        guard let startAt = instance.startAt, let endAt = instance.endAt else { return false }
        return now >= startAt && now < endAt
    }
}

public struct InProgressRow: Decodable {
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

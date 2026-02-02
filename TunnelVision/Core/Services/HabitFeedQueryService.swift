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
    private let mapper: HabitFeedMapper
    private let shieldRepository: ShieldRepository

    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        mapper: HabitFeedMapper,
        shieldRepository: ShieldRepository
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.mapper = mapper
        self.shieldRepository = shieldRepository
    }

    // MARK: - Public

    public func clearCaches() async {
        // Caching is now handled by the SyncingHabitRepository
    }

    public func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { throw CoreError.notAuthenticated }

        let weekWindow = computeWeekWindow(for: date)
        
        // Query existing data first, create missing occurrences in background
        let queryResult = try await queryInProgressRows(userId: userId, fromDayKey: weekWindow.fromKey, toDayKey: weekWindow.toKey)
        var rows = queryResult.rows
        let habits = queryResult.habits
        
        // Background: ensure occurrences for habits without data
        ensureOccurrencesInBackground(
            habits: habits,
            existingRows: rows,
            weekWindow: weekWindow
        )

        rows = deduplicateRows(rows)

        if rows.isEmpty {
            rows = buildFallbackRows(habits: habits, selectedDate: date)
        }

        let recurrenceData = buildRecurrenceData(from: habits)
        rows = filterRowsByRecurrence(rows, recurrenceData: recurrenceData)
        rows = ensureSelectedDayRows(
            rows: rows,
            habits: habits,
            selectedDate: date,
            recurrenceData: recurrenceData
        )

        let dayProgress = mapDayProgress(rows: rows, dayKeys: weekWindow.dayKeys)
        var window: [String: Double] = [:]
        for progress in dayProgress { window[progress.dayKey] = progress.fraction }

        let selectedKey = DayKeyUtils.dayKey(date)
        let dayRows = rows.filter { $0.dayKey == selectedKey }
        
        // Pass pre-fetched habits to avoid N+1 queries in mapper
        let instances = await mapper.mapRowsToInstances(
            dayRows,
            habits: habits,
            selectedDate: date,
            allowedDays: recurrenceData.allowedDays,
            shieldRepository: shieldRepository,
            autoStartHandler: { _ in
                // Auto-start is now handled by HabitSystemEngine during app maintenance
            }
        )

        let isToday = Date.tv_calendar.isDateInToday(date)
        let (now, upcoming, completed, skipped) = classifyInstances(instances, isToday: isToday)

        let bundle = HabitDayBundle(dateKey: selectedKey, now: now, upcoming: upcoming, completed: completed, skipped: skipped, windowStats: window)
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
        existingRows: [HabitOccurrenceRow],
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
    private func findHabitsNeedingOccurrences(
        habits: [Habit],
        existingRows: [HabitOccurrenceRow],
        dayKeys: [String]
    ) -> Set<UUID> {
        // Build set of (habitId, dayKey) pairs that already have occurrences
        var existingPairs = Set<String>()
        for row in existingRows {
            existingPairs.insert("\(row.habitId)|\(row.dayKey)")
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
    private func ensureOccurrencesForHabits(
        startDate: Date,
        endDate: Date
    ) async {
        do {
            _ = try await habitRepository.ensureOccurrences(startDate: startDate, endDate: endDate)
        } catch {
        }
    }

    // MARK: - Querying

    /// Query result containing both rows and the original habits (to avoid re-fetching)
    private struct QueryResult {
        let rows: [HabitOccurrenceRow]
        let habits: [Habit]
    }
    
    private func queryInProgressRows(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> QueryResult {
        async let habitsTask = self.habitRepository.fetchHabits(userId: userId)
        async let occsTask = self.habitRepository.fetchHabitOccurrences(userId: userId, fromDayKey: fromDayKey, toDayKey: toDayKey)
        
        let (habits, occs) = try await (habitsTask, occsTask)
        
        // Deduplicate habits by ID, keeping the most recently updated one
        let deduplicatedHabits = Dictionary(habits.map { ($0.id, $0) }, uniquingKeysWith: { habit1, habit2 in
            return habit1.updatedAt > habit2.updatedAt ? habit1 : habit2
        })
        let habitMap = deduplicatedHabits

        let rows = occs.compactMap { occ -> HabitOccurrenceRow? in
            guard let habit = habitMap[occ.habitId] else { return nil }
            return HabitOccurrenceRow(
                habitId: habit.id,
                userId: habit.userId,
                title: habit.title,
                emoji: habit.emoji,
                habitType: habit.habitType.rawValue,
                timezone: habit.timezone,
                dayKey: occ.dayKey,
                occurrenceId: occ.id,
                startAt: occ.startAt,
                endAt: occ.endAt,
                updatedAt: occ.updatedAt,
                progressId: occ.progress?.id,
                value: occ.progress?.value,
                unit: occ.progress?.unit.rawValue,
                completed: occ.progress?.completed,
                isSkipped: occ.progress?.isSkipped,
                completedAt: occ.progress?.completedAt,
                progressUpdatedAt: occ.progress?.updatedAt
            )
        }
        
        return QueryResult(rows: rows, habits: Array(deduplicatedHabits.values))
    }

    private func buildFallbackRows(habits: [Habit], selectedDate: Date) -> [HabitOccurrenceRow] {
        let dayKey = DayKeyUtils.dayKey(selectedDate)
        return habits.map { h in
            HabitOccurrenceRow(
                habitId: h.id,
                userId: h.userId,
                title: h.title,
                emoji: h.emoji,
                habitType: h.habitType.rawValue,
                timezone: h.timezone,
                dayKey: dayKey,
                occurrenceId: nil,
                startAt: nil,
                endAt: nil,
                updatedAt: nil,
                progressId: nil,
                value: nil,
                unit: nil,
                completed: false,
                isSkipped: false,
                completedAt: nil,
                progressUpdatedAt: nil
            )
        }
    }

    // MARK: - Deduplication & filtering

    private func deduplicateRows(_ rows: [HabitOccurrenceRow]) -> [HabitOccurrenceRow] {
        var seen: [String: HabitOccurrenceRow] = [:]
        for row in rows {
            let key = "\(row.habitId)_\(row.dayKey)"
            if let existing = seen[key] {
                let existingHasData = existing.value != nil || existing.completed == true
                let newHasData = row.value != nil || row.completed == true
                if newHasData && !existingHasData { seen[key] = row }
            } else { seen[key] = row }
        }
        return Array(seen.values)
    }

    private func filterRowsByRecurrence(_ rows: [HabitOccurrenceRow], recurrenceData: RecurrenceData) -> [HabitOccurrenceRow] {
        guard !rows.isEmpty, !recurrenceData.metas.isEmpty else { return rows }
        
        let metaByHabit = Dictionary(recurrenceData.metas.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        
        return rows.filter { row in
            guard let meta = metaByHabit[row.habitId] else { return true }
            if let minKey = meta.firstDayKey, row.dayKey < minKey { return false }
            
            guard let date = row.dayKey.dayKeyToDate() else { return true }
            let weekday = calendar.component(.weekday, from: date)
            let isoWeekday = (weekday == 1) ? 7 : Int16(weekday - 1)
            
            guard let allowed = recurrenceData.allowedDays[row.habitId], !allowed.isEmpty else { return true }
            return allowed.contains(isoWeekday)
        }
    }

    /// Ensures the selected day has a row for each habit that should appear, even if the occurrence was deleted.
    private func ensureSelectedDayRows(
        rows: [HabitOccurrenceRow],
        habits: [Habit],
        selectedDate: Date,
        recurrenceData: RecurrenceData
    ) -> [HabitOccurrenceRow] {
        guard !habits.isEmpty else { return rows }
        let selectedKey = DayKeyUtils.dayKey(selectedDate)
        let existingHabitIds = Set(rows.filter { $0.dayKey == selectedKey }.map(\.habitId))
        var updated = rows

        let weekday = calendar.component(.weekday, from: selectedDate)
        let isoWeekday = (weekday == 1) ? 7 : Int16(weekday - 1)
        let metaByHabit = Dictionary(recurrenceData.metas.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for habit in habits {
            guard !existingHabitIds.contains(habit.id) else { continue }
            if let meta = metaByHabit[habit.id],
               let minKey = meta.firstDayKey,
               selectedKey < minKey {
                continue
            }
            if let allowed = recurrenceData.allowedDays[habit.id], !allowed.isEmpty {
                guard allowed.contains(isoWeekday) else { continue }
            }

            updated.append(
                HabitOccurrenceRow(
                    habitId: habit.id,
                    userId: habit.userId,
                    title: habit.title,
                    emoji: habit.emoji,
                    habitType: habit.habitType.rawValue,
                    timezone: habit.timezone,
                    dayKey: selectedKey,
                    occurrenceId: nil,
                    startAt: nil,
                    endAt: nil,
                    updatedAt: nil,
                    progressId: nil,
                    value: nil,
                    unit: nil,
                    completed: false,
                    isSkipped: false,
                    completedAt: nil,
                    progressUpdatedAt: nil
                )
            )
        }
        return updated
    }

    private func buildRecurrenceData(from habits: [Habit]) -> RecurrenceData {
        let metas = habits.map { habit in
            HabitRecurrenceMeta(
                id: habit.id,
                frequency: habit.recurrence.frequency,
                firstDayKey: habit.createdAt.tv_dayKey()
            )
        }

        var daysMap: [UUID: [Int16]] = [:]
        var allowedDays: [UUID: Set<Int16>] = [:]
        
        for habit in habits {
            let days = habit.recurrence.days.sorted().map(Int16.init)
            daysMap[habit.id] = days
            
            let explicit = days
            let finalDays: [Int16] = explicit.isEmpty ? defaultDays(for: habit.recurrence.frequency) : explicit
            allowedDays[habit.id] = Set(finalDays)
        }

        return RecurrenceData(metas: metas, daysMap: daysMap, allowedDays: allowedDays)
    }

    private func defaultDays(for frequency: FrequencyType) -> [Int16] {
        switch frequency {
        case .weekdays: return [1, 2, 3, 4, 5]
        case .weekends: return [6, 7]
        default: return Array(1...7).map(Int16.init)
        }
    }

    private func mapDayProgress(rows: [HabitOccurrenceRow], dayKeys: [String]) -> [DayProgress] {
        let grouped = Dictionary(grouping: rows, by: { $0.dayKey })
        return dayKeys.map { key in
            let items = grouped[key] ?? []
            return DayProgress(dayKey: key, total: items.count, completed: items.filter { $0.completed ?? false }.count)
        }
    }

    private func classifyInstances(_ instances: [HabitInstance], isToday: Bool) -> (now: [HabitInstance], upcoming: [HabitInstance], completed: [HabitInstance], skipped: [HabitInstance]) {
        let skipped = instances.filter { $0.skipped }
        let completed = instances.filter { $0.completed && !$0.skipped }
        let inProgress = instances.filter { !$0.completed && !$0.skipped }
        
        if isToday {
            let now = Date()
            let active = inProgress.filter { instance in
                switch instance.type {
                case .track:
                    return true
                case .timer:
                    return instance.hasBeenStarted
                case .schedule:
                    return instance.hasBeenStarted || isScheduleWindowActive(instance, now: now)
                }
            }
            let upcoming = inProgress.filter { !active.contains($0) }
            return (active, upcoming, completed, skipped)
        } else {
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

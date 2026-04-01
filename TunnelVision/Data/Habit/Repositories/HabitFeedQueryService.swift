import Foundation

public final class HabitFeedQueryService: HabitFeedQueryServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let calendar = Date.tv_calendar
    private let mapper: HabitFeedMapper
    private let shieldRepository: ShieldRepositoryProtocol

    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        mapper: HabitFeedMapper,
        shieldRepository: ShieldRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.mapper = mapper
        self.shieldRepository = shieldRepository
    }

    public func clearCaches() async {
        // Caching is handled by the repository layer.
    }

    public func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            throw DomainError.notAuthenticated
        }

        let selectedKey = DayKeyUtils.dayKey(date)
        let isToday = Date.tv_calendar.isDateInToday(date)
        let weekWindow = computeWeekWindow(for: date)
        let queryFromKey = extendedFromKeyIfNeeded(
            weekWindow: weekWindow,
            selectedKey: selectedKey,
            isToday: isToday
        )

        // Query existing data first, create missing occurrences in background
        let queryResult = try await queryInProgressRows(
            userId: userId,
            fromDayKey: queryFromKey,
            toDayKey: weekWindow.toKey
        )
        var rows = queryResult.rows
        let habits = queryResult.habits
        let buddiesByHabit = queryResult.buddiesByHabit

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
        rows = applyWeeklyFrequencyTargets(
            rows: rows,
            recurrenceData: recurrenceData,
            weekWindow: weekWindow
        )

        let dayProgress = mapDayProgress(rows: rows, dayKeys: weekWindow.dayKeys)
        var window: [String: Double] = [:]
        for progress in dayProgress {
            window[progress.dayKey] = progress.fraction
        }

        let dayRows = rows.filter { $0.dayKey == selectedKey }

        var instances = await mapper.mapRowsToInstances(
            dayRows,
            habits: habits,
            buddiesByHabit: buddiesByHabit,
            selectedDate: date,
            allowedDays: recurrenceData.allowedDays,
            shieldRepository: shieldRepository,
            autoStartHandler: { _ in
                // Auto-start is handled by HabitSystemEngine during app maintenance.
            }
        )

        if isToday, let previousKey = selectedKey.previousDayKey {
            instances = await mergeOvernightCarryover(
                into: instances,
                previousKey: previousKey,
                rows: rows,
                habits: habits,
                buddiesByHabit: buddiesByHabit,
                recurrenceData: recurrenceData,
                now: Date.now
            )
        }

        let (now, upcoming, completed, skipped) = classifyInstances(instances, isToday: isToday)

        let bundle = HabitDayBundle(
            dateKey: selectedKey,
            now: now,
            upcoming: upcoming,
            completed: completed,
            skipped: skipped,
            windowStats: window
        )
        return (bundle, dayProgress)
    }

    // MARK: - Week window

    private struct WeekWindow {
        let startOfWeek: Date
        let endOfWeek: Date
        let fromKey: String
        let toKey: String
        let dayKeys: [String]
    }

    private func computeWeekWindow(for date: Date) -> WeekWindow {
        var cal = calendar
        cal.firstWeekday = 2
        let start = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)) ?? date.tv_midnightUTC()
        let end = cal.date(byAdding: .day, value: 6, to: start) ?? date
        let dayKeys: [String] = (0..<7).compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: offset, to: start) else { return nil }
            return DayKeyUtils.dayKey(day)
        }
        return WeekWindow(
            startOfWeek: start,
            endOfWeek: end,
            fromKey: DayKeyUtils.dayKey(start),
            toKey: DayKeyUtils.dayKey(end),
            dayKeys: dayKeys
        )
    }

    private func extendedFromKeyIfNeeded(
        weekWindow: WeekWindow,
        selectedKey: String,
        isToday: Bool
    ) -> String {
        guard isToday, let previousKey = selectedKey.previousDayKey else {
            return weekWindow.fromKey
        }
        return previousKey < weekWindow.fromKey ? previousKey : weekWindow.fromKey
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

        guard !habitsNeedingOccurrences.isEmpty else { return }

        let repository = habitRepository
        let start = weekWindow.startOfWeek
        let end = weekWindow.endOfWeek

        Task(priority: .utility) {
            do {
                _ = try await repository.ensureOccurrences(startDate: start, endDate: end)
            } catch {
                #if DEBUG
                print("⚠️ [HabitFeedQueryService] Failed to backfill occurrences: \(error)")
                #endif
            }
        }
    }

    private func findHabitsNeedingOccurrences(
        habits: [Habit],
        existingRows: [HabitOccurrenceRow],
        dayKeys: [String]
    ) -> Set<UUID> {
        var existingPairs = Set<String>()
        for row in existingRows {
            existingPairs.insert("\(row.habitId)|\(row.dayKey)")
        }

        var needsCreation = Set<UUID>()
        for habit in habits {
            for dayKey in dayKeys {
                let pairKey = "\(habit.id)|\(dayKey)"
                if !existingPairs.contains(pairKey) {
                    needsCreation.insert(habit.id)
                    break
                }
            }
        }

        return needsCreation
    }

    // MARK: - Querying

    private struct QueryResult {
        let rows: [HabitOccurrenceRow]
        let habits: [Habit]
        let buddiesByHabit: [UUID: HabitFriend]
    }

    private func queryInProgressRows(
        userId: UUID,
        fromDayKey: String,
        toDayKey: String
    ) async throws -> QueryResult {
        async let habitsTask = habitRepository.fetchHabits(userId: userId)
        async let occsTask = habitRepository.fetchHabitOccurrences(
            userId: userId,
            fromDayKey: fromDayKey,
            toDayKey: toDayKey
        )

        let (habits, occs) = try await (habitsTask, occsTask)

        let deduplicatedHabits = Dictionary(
            habits.map { ($0.id, $0) },
            uniquingKeysWith: { habit1, habit2 in
                habit1.updatedAt > habit2.updatedAt ? habit1 : habit2
            }
        )

        let rows = occs.compactMap { occ -> HabitOccurrenceRow? in
            guard let habit = deduplicatedHabits[occ.habitId] else { return nil }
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

        let habitIds = Array(deduplicatedHabits.keys)
        let buddiesByHabit: [UUID: HabitFriend]
        do {
            buddiesByHabit = try await habitRepository.fetchHabitBuddies(habitIds: habitIds)
        } catch {
            buddiesByHabit = [:]
        }

        return QueryResult(
            rows: rows,
            habits: Array(deduplicatedHabits.values),
            buddiesByHabit: buddiesByHabit
        )
    }

    private func buildFallbackRows(habits: [Habit], selectedDate: Date) -> [HabitOccurrenceRow] {
        let dayKey = DayKeyUtils.dayKey(selectedDate)
        return habits.map { habit in
            HabitOccurrenceRow(
                habitId: habit.id,
                userId: habit.userId,
                title: habit.title,
                emoji: habit.emoji,
                habitType: habit.habitType.rawValue,
                timezone: habit.timezone,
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

    // MARK: - Deduplication & Filtering

    private func deduplicateRows(_ rows: [HabitOccurrenceRow]) -> [HabitOccurrenceRow] {
        var seen: [String: HabitOccurrenceRow] = [:]
        for row in rows {
            let key = "\(row.habitId)_\(row.dayKey)"
            if let existing = seen[key] {
                let existingHasData = existing.value != nil || existing.completed == true
                let newHasData = row.value != nil || row.completed == true
                if newHasData && !existingHasData {
                    seen[key] = row
                }
            } else {
                seen[key] = row
            }
        }
        return Array(seen.values)
    }

    private func filterRowsByRecurrence(
        _ rows: [HabitOccurrenceRow],
        recurrenceData: RecurrenceData
    ) -> [HabitOccurrenceRow] {
        guard !rows.isEmpty, !recurrenceData.metas.isEmpty else { return rows }

        let metaByHabit = Dictionary(
            recurrenceData.metas.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        return rows.filter { row in
            guard let meta = metaByHabit[row.habitId] else { return true }
            if let minKey = meta.firstDayKey, row.dayKey < minKey { return false }
            if let target = meta.timesPerWeekTarget, target > 0 {
                return true
            }

            guard let date = row.dayKey.dayKeyToDate() else { return true }
            let weekday = calendar.component(.weekday, from: date)
            let isoWeekday = (weekday == 1) ? 7 : Int16(weekday - 1)

            guard let allowed = recurrenceData.allowedDays[row.habitId], !allowed.isEmpty else { return true }
            return allowed.contains(isoWeekday)
        }
    }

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
        let metaByHabit = Dictionary(
            recurrenceData.metas.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        for habit in habits {
            guard !existingHabitIds.contains(habit.id) else { continue }
            let meta = metaByHabit[habit.id]
            if let minKey = meta?.firstDayKey, selectedKey < minKey {
                continue
            }
            let hasWeeklyTarget = (meta?.timesPerWeekTarget ?? 0) > 0
            if !hasWeeklyTarget,
               let allowed = recurrenceData.allowedDays[habit.id],
               !allowed.isEmpty {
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
                firstDayKey: habit.createdAt.tv_dayKey(),
                timesPerWeekTarget: normalizedWeeklyTarget(for: habit.recurrence)
            )
        }

        var daysMap: [UUID: [Int16]] = [:]
        var allowedDays: [UUID: Set<Int16>] = [:]

        for habit in habits {
            let days = habit.recurrence.days.sorted().map(Int16.init)
            daysMap[habit.id] = days

            let explicit = days
            let hasWeeklyTarget = normalizedWeeklyTarget(for: habit.recurrence) != nil
            let finalDays: [Int16]
            if hasWeeklyTarget {
                finalDays = Array(1...7).map(Int16.init)
            } else {
                finalDays = explicit.isEmpty ? defaultDays(for: habit.recurrence.frequency) : explicit
            }
            allowedDays[habit.id] = Set(finalDays)
        }

        return RecurrenceData(metas: metas, daysMap: daysMap, allowedDays: allowedDays)
    }

    private func defaultDays(for frequency: FrequencyType) -> [Int16] {
        switch frequency {
        case .weekdays:
            return [1, 2, 3, 4, 5]
        case .weekends:
            return [6, 7]
        case .weekly:
            return Array(1...7).map(Int16.init)
        default:
            return Array(1...7).map(Int16.init)
        }
    }

    private func normalizedWeeklyTarget(for recurrence: Habit.RecurrenceData) -> Int? {
        if let target = recurrence.timesPerWeekTarget, target > 0 {
            return min(6, target)
        }
        if recurrence.frequency == .weekly,
           recurrence.days.count > 1,
           recurrence.days == Set(1...min(6, recurrence.days.count)) {
            return min(6, recurrence.days.count)
        }
        return nil
    }

    private func applyWeeklyFrequencyTargets(
        rows: [HabitOccurrenceRow],
        recurrenceData: RecurrenceData,
        weekWindow: WeekWindow
    ) -> [HabitOccurrenceRow] {
        guard !rows.isEmpty else { return rows }

        let weeklyTargetsByHabit = Dictionary(
            recurrenceData.metas.compactMap { meta -> (UUID, Int)? in
                guard let target = meta.timesPerWeekTarget, target > 0 else { return nil }
                return (meta.id, target)
            },
            uniquingKeysWith: { first, _ in first }
        )
        guard !weeklyTargetsByHabit.isEmpty else { return rows }

        let weekDayKeys = weekWindow.dayKeys.sorted()
        let weekDayKeySet = Set(weekDayKeys)
        var completedDaysByHabit: [UUID: Set<String>] = [:]
        for row in rows where weekDayKeySet.contains(row.dayKey) {
            guard row.completed == true, row.isSkipped != true else { continue }
            completedDaysByHabit[row.habitId, default: []].insert(row.dayKey)
        }

        var thresholdIndexByHabit: [UUID: Int] = [:]
        for (habitId, target) in weeklyTargetsByHabit {
            guard target > 0 else { continue }
            let completedDays = completedDaysByHabit[habitId] ?? []
            var cumulative = 0
            for (index, dayKey) in weekDayKeys.enumerated() {
                if completedDays.contains(dayKey) {
                    cumulative += 1
                }
                if cumulative >= target {
                    thresholdIndexByHabit[habitId] = index
                    break
                }
            }
        }

        let dayIndexMap = Dictionary(uniqueKeysWithValues: weekDayKeys.enumerated().map { ($1, $0) })
        return rows.map { row in
            guard weekDayKeySet.contains(row.dayKey) else { return row }
            guard thresholdIndexByHabit[row.habitId] != nil else { return row }
            guard row.completed != true else { return row }
            guard let dayIndex = dayIndexMap[row.dayKey],
                  let thresholdIndex = thresholdIndexByHabit[row.habitId],
                  dayIndex > thresholdIndex else { return row }
            return rowMarkedCompleted(row)
        }
    }

    private func rowMarkedCompleted(_ row: HabitOccurrenceRow) -> HabitOccurrenceRow {
        HabitOccurrenceRow(
            habitId: row.habitId,
            userId: row.userId,
            title: row.title,
            emoji: row.emoji,
            habitType: row.habitType,
            timezone: row.timezone,
            dayKey: row.dayKey,
            occurrenceId: row.occurrenceId,
            startAt: row.startAt,
            endAt: row.endAt,
            updatedAt: row.updatedAt,
            progressId: row.progressId,
            value: row.value ?? 100,
            unit: row.unit ?? ProgressUnit.percent.rawValue,
            completed: true,
            isSkipped: false,
            completedAt: row.completedAt,
            progressUpdatedAt: row.progressUpdatedAt
        )
    }

    private func mapDayProgress(rows: [HabitOccurrenceRow], dayKeys: [String]) -> [DayProgress] {
        let grouped = Dictionary(grouping: rows, by: { $0.dayKey })
        return dayKeys.map { key in
            let items = grouped[key] ?? []
            return DayProgress(
                dayKey: key,
                total: items.count,
                completed: items.filter { $0.completed ?? false }.count
            )
        }
    }

    // MARK: - Overnight Carryover

    private func mergeOvernightCarryover(
        into instances: [HabitInstance],
        previousKey: String,
        rows: [HabitOccurrenceRow],
        habits: [Habit],
        buddiesByHabit: [UUID: HabitFriend],
        recurrenceData: RecurrenceData,
        now: Date
    ) async -> [HabitInstance] {
        guard let previousDate = previousKey.dayKeyToDate() else { return instances }
        var previousRows = rows.filter { $0.dayKey == previousKey }
        if previousRows.isEmpty {
            let fallbackRows = buildFallbackRows(habits: habits, selectedDate: previousDate)
            previousRows = filterRowsByRecurrence(fallbackRows, recurrenceData: recurrenceData)
        }
        guard !previousRows.isEmpty else { return instances }

        let previousInstances = await mapper.mapRowsToInstances(
            previousRows,
            habits: habits,
            buddiesByHabit: buddiesByHabit,
            selectedDate: previousDate,
            allowedDays: recurrenceData.allowedDays,
            shieldRepository: shieldRepository,
            autoStartHandler: { _ in
                // Auto-start is handled by HabitSystemEngine during app maintenance.
            }
        )

        let carryover = previousInstances.filter { isActiveOvernight($0, now: now) }
        guard !carryover.isEmpty else { return instances }

        var merged = instances
        for item in carryover {
            if let index = merged.firstIndex(where: { $0.id == item.id }) {
                merged[index] = item
            } else {
                merged.append(item)
            }
        }
        return sortInstances(merged)
    }

    private func isActiveOvernight(_ instance: HabitInstance, now: Date) -> Bool {
        guard instance.type == .schedule else { return false }
        guard let startAt = instance.startAt, let endAt = instance.endAt else { return false }
        return now >= startAt && now < endAt
    }

    private func sortInstances(_ instances: [HabitInstance]) -> [HabitInstance] {
        instances.sorted { (a, b) in
            switch (a.startAt, b.startAt) {
            case let (x?, y?):
                if x != y { return x < y }
                if a.name != b.name { return a.name < b.name }
                return a.id.uuidString < b.id.uuidString
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                if a.name != b.name { return a.name < b.name }
                return a.id.uuidString < b.id.uuidString
            }
        }
    }

    private func classifyInstances(
        _ instances: [HabitInstance],
        isToday: Bool
    ) -> (now: [HabitInstance], upcoming: [HabitInstance], completed: [HabitInstance], skipped: [HabitInstance]) {
        let skipped = instances.filter { $0.skipped }
        let completed = instances.filter { $0.completed && !$0.skipped }
        let inProgress = instances.filter { !$0.completed && !$0.skipped }

        if isToday {
            let now = Date.now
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
        }

        let now = Date.now
        let carryover = inProgress.filter { isActiveCarryover($0, now: now) }
        if carryover.isEmpty {
            return ([], inProgress, completed, skipped)
        }
        let upcoming = inProgress.filter { !carryover.contains($0) }
        return (carryover, upcoming, completed, skipped)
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
        guard let startAt = instance.startAt, let rawEndAt = instance.endAt else { return false }
        var endAt = rawEndAt
        if endAt <= startAt {
            endAt = endAt.addingTimeInterval(24 * 60 * 60)
        }
        return now >= startAt && now < endAt
    }
}

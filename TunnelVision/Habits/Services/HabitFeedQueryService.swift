import Foundation
import Supabase

// MARK: - Protocol

protocol HabitFeedQueryServiceType {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    func clearCaches() async
}

// MARK: - Implementation

final class HabitFeedQueryService: HabitFeedQueryServiceType {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    private let calendar = Date.tv_calendar
    private let recurrenceService: HabitRecurrenceMetaServiceType
    private let autoStartService: HabitScheduleAutoStartServiceType
    private let mappingService: HabitFeedMappingServiceType
    private let occurrenceCache = OccurrenceCache()

    init(
        client: SupabaseClient = SupabaseManager.shared.client,
        getCurrentUserId: @escaping () -> UUID? = { SupabaseManager.shared.currentUser?.id },
        recurrenceService: HabitRecurrenceMetaServiceType = HabitRecurrenceMetaService(),
        autoStartService: HabitScheduleAutoStartServiceType = HabitScheduleAutoStartService.shared,
        mappingService: HabitFeedMappingServiceType = HabitFeedMappingService()
    ) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
        self.recurrenceService = recurrenceService
        self.autoStartService = autoStartService
        self.mappingService = mappingService
    }

    // MARK: - Public

    func clearCaches() async {
        await recurrenceService.clearCache()
        await occurrenceCache.clear()
        HabitLogger.debug("HabitFeedQueryService: cleared all caches")
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }

        #if DEBUG
        let t0 = CFAbsoluteTimeGetCurrent()
        #endif
        let weekWindow = computeWeekWindow(for: date)
        #if DEBUG
        let tWindow = CFAbsoluteTimeGetCurrent()
        #endif
        try await ensureOccurrences(userId: userId, dayKeys: weekWindow.dayKeys)
        #if DEBUG
        let tEnsure = CFAbsoluteTimeGetCurrent()
        #endif

        var rows = try await queryInProgressRows(userId: userId, fromDayKey: weekWindow.fromKey, toDayKey: weekWindow.toKey)
        #if DEBUG
        let tQuery = CFAbsoluteTimeGetCurrent()
        #endif
        HabitLogger.debug("queryInProgressRows: \(rows.count) rows")

        rows = deduplicateRows(rows)

        if rows.isEmpty {
            HabitLogger.debug("No rows - fallback to direct habit fetch")
            rows = try await fetchHabitsAsFallback(userId: userId, selectedDate: date)
        }
        #if DEBUG
        let tFallback = CFAbsoluteTimeGetCurrent()
        #endif

        let recurrenceData = try await recurrenceService.getOrFetch(userId: userId)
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
        let instances = try await mappingService.mapRowsToInstances(
            feedRows,
            selectedDate: date,
            allowedDays: recurrenceData.allowedDays,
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

    // MARK: - Occurrence creation

    private func ensureOccurrences(userId: UUID, dayKeys: [String]) async throws {
        let normalizedKeys = DayKeyUtils.normalize(dayKeys)
        guard !normalizedKeys.isEmpty else { return }
        let recurrenceData = try await recurrenceService.getOrFetch(userId: userId)
        guard !recurrenceData.metas.isEmpty else { return }

        let habitIds = recurrenceData.metas.map(\.id)
        var weekdayByKey: [String: Int16] = [:]
        for key in normalizedKeys {
            if let dow = recurrenceService.weekdayForDayKey(key) { weekdayByKey[key] = dow }
        }
        var firstDayKeyByHabit: [UUID: String] = [:]
        for meta in recurrenceData.metas {
            if let key = meta.firstDayKey { firstDayKeyByHabit[meta.id] = key }
        }

        for rawKey in normalizedKeys {
            let key = DayKeyUtils.sanitize(rawKey)
            guard let weekday = weekdayByKey[key] else { continue }
            let scheduledHabits = habitIds.filter { id in
                if let minKey = firstDayKeyByHabit[id], key < minKey { return false }
                guard let days = recurrenceData.allowedDays[id] else { return true }
                return days.contains(weekday)
            }
            guard !scheduledHabits.isEmpty else { continue }
            let (missing, cached) = await occurrenceCache.missingHabits(for: key, allHabits: scheduledHabits)
            guard !missing.isEmpty else { continue }
            var updated = cached
            for habitId in missing {
                do {
                    _ = try await ensureOccurrence(habitId: habitId, dayKey: key)
                    updated.insert(habitId)
                } catch {
                    // Silently ignore - habit may have been deleted (foreign key violation)
                    // This is expected after habit deletion before recurrence cache refreshes
                }
            }
            await occurrenceCache.store(updated, for: key)
        }
    }

    private func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID {
        let normalizedKey = DayKeyUtils.sanitize(dayKey)
        if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.uuidString, day_key: normalizedKey)
        do {
            let res = try await client.from("habit_occurrences")
                .upsert(payload, onConflict: "habit_id,day_key").select("id").single().execute()
            struct Row: Decodable { let id: UUID }
            return try JSONDecoder.tv().decode(Row.self, from: res.data).id
        } catch {
            if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
            throw error
        }
    }

    private func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        let res = try await client.from("habit_occurrences").select("id")
            .eq("habit_id", value: habitId.uuidString).eq("day_key", value: dayKey).limit(1).execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }

    // MARK: - Querying

    private struct InProgressRow: Decodable {
        let habit_id: UUID; let user_id: UUID; let title: String?; let emoji: String?; let habit_type: String?; let timezone: String?
        let day_key: String; let start_at: Date?; let end_at: Date?; let updated_at: Date?; let progress_updated_at: Date?
        let value: Double?; let unit: String?; let completed: Bool?; let is_skipped: Bool?; let completed_at: Date?
    }

    private struct OccurrenceRow: Decodable {
        struct HabitNested: Decodable { let id: UUID; let user_id: UUID; let title: String?; let emoji: String?; let habit_type: String?; let timezone: String?; let updated_at: Date? }
        struct ProgressNested: Decodable { let value: Double?; let unit: String?; let completed: Bool?; let is_skipped: Bool?; let completed_at: Date?; let updated_at: Date? }
        let habit_id: UUID; let day_key: String; let start_at: Date?; let end_at: Date?; let updated_at: Date?
        let habits: HabitNested?; let habit_progress: [ProgressNested]
    }

    private func queryInProgressRows(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [InProgressRow] {
        let res = try await client.from("habit_occurrences")
            .select("""
                habit_id,day_key,start_at,end_at,updated_at,
                habits:habits(id,user_id,title,emoji,habit_type,timezone,updated_at),
                habit_progress:habit_progress(value,unit,completed,is_skipped,completed_at,updated_at)
            """)
            .gte("day_key", value: fromDayKey).lte("day_key", value: toDayKey)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .order("day_key", ascending: true).order("start_at", ascending: true, nullsFirst: true)
            .execute()
        let dec = JSONDecoder.tv(); dec.dateDecodingStrategy = .tv_iso8601Compatible
        let occRows = try dec.decode([OccurrenceRow].self, from: res.data)
        return occRows.compactMap { occ -> InProgressRow? in
            guard let habit = occ.habits else { return nil }
            let progress = occ.habit_progress.first
            return InProgressRow(habit_id: occ.habit_id, user_id: habit.user_id, title: habit.title, emoji: habit.emoji,
                habit_type: habit.habit_type, timezone: habit.timezone, day_key: occ.day_key, start_at: occ.start_at,
                end_at: occ.end_at, updated_at: occ.updated_at, progress_updated_at: progress?.updated_at,
                value: progress?.value, unit: progress?.unit, completed: progress?.completed, is_skipped: progress?.is_skipped, completed_at: progress?.completed_at)
        }
    }

    private func fetchHabitsAsFallback(userId: UUID, selectedDate: Date) async throws -> [InProgressRow] {
        let res = try await client.from("habits").select("id,user_id,title,emoji,habit_type,timezone").eq("user_id", value: userId.uuidString).execute()
        struct HabitRow: Decodable { let id: UUID; let user_id: UUID; let title: String?; let emoji: String?; let habit_type: String?; let timezone: String? }
        let habits = try JSONDecoder.tv().decode([HabitRow].self, from: res.data)
        let dayKey = DayKeyUtils.dayKey(selectedDate)
        return habits.map { h in InProgressRow(habit_id: h.id, user_id: h.user_id, title: h.title, emoji: h.emoji, habit_type: h.habit_type, timezone: h.timezone, day_key: dayKey, start_at: nil, end_at: nil, updated_at: nil, progress_updated_at: nil, value: nil, unit: nil, completed: false, is_skipped: false, completed_at: nil) }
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
        let metaByHabit = Dictionary(uniqueKeysWithValues: recurrenceData.metas.map { ($0.id, $0) })
        return rows.filter { row in
            guard let meta = metaByHabit[row.habit_id] else { return true }
            if let minKey = meta.firstDayKey, row.day_key < minKey { return false }
            guard let weekday = weekday(for: row.day_key) else { return true }
            guard let allowed = recurrenceData.allowedDays[row.habit_id], !allowed.isEmpty else { return true }
            return allowed.contains(weekday)
        }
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
            // Active = not completed/skipped AND (track habit OR timer/schedule that has been started)
            let active = inProgress.filter { instance in
                switch instance.type {
                case .track:
                    return true  // Track habits are always "now"
                case .timer, .schedule:
                    // Timer/schedule is "now" only if user has actually started it
                    return instance.hasBeenStarted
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
}

// MARK: - Occurrence cache actor

private actor OccurrenceCache {
    private var storage: [String: Set<UUID>] = [:]
    func missingHabits(for key: String, allHabits: [UUID]) -> (missing: [UUID], cached: Set<UUID>) {
        let current = storage[key] ?? Set<UUID>()
        guard !current.isEmpty else { return (allHabits, current) }
        return (allHabits.filter { !current.contains($0) }, current)
    }
    func store(_ set: Set<UUID>, for key: String) { storage[key] = set }
    func clear() { storage.removeAll() }
}

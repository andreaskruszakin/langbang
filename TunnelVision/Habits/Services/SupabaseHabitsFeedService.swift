import Foundation
import Supabase

// MARK: - Supabase-backed implementation for Habits screen

final class SupabaseHabitsFeedService: HabitsFeedService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    private let calendar = Date.tv_calendar
    private let occurrenceCache = OccurrenceCache()
    private let scheduleAutoStartBuffer = ScheduleAutoActionBuffer()

    init(client: SupabaseClient? = nil, getCurrentUserId: (() -> UUID?)? = nil) {
        let mgr = SupabaseManager.shared
        self.client = client ?? mgr.client
        self.getCurrentUserId = getCurrentUserId ?? { SupabaseManager.shared.currentUser?.id }
    }

    // MARK: Public API

    func loadDay(date: Date) async throws -> HabitDayBundle {
        let (bundle, _) = try await loadDayWithProgress(date: date)
        return bundle
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }

        // Build one-week window anchored to Monday to compute calendar gauges
        var cal = calendar; cal.firstWeekday = 2
        let startOfWeek: Date = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)) ?? date.tv_midnightUTC()
        let endOfWeek = cal.date(byAdding: .day, value: 6, to: startOfWeek) ?? date
        let fromKey = Self.dayKey(startOfWeek)
        let toKey = Self.dayKey(endOfWeek)

        let dayKeysToEnsure: [String] = (0..<7).compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: offset, to: startOfWeek) else { return nil }
            return Self.dayKey(d)
        }
        try await ensureOccurrencesForHabits(userId: userId, dayKeys: dayKeysToEnsure)

        // Fetch all occurrences in the week for current user
        var rows = try await queryInProgressRows(userId: userId, fromDayKey: fromKey, toDayKey: toKey)
#if DEBUG
        let originalCount = rows.count
#endif
        // Apply client-side recurrence filtering so that only days matching
        // `habit_recurrences` + `habit_recurrence_days` are shown in the UI.
        rows = try await filterRowsByRecurrence(rows, userId: userId)
#if DEBUG
        print("[SupabaseHabitsFeedService] loadDay date=\(date) rows=\(rows.count) (filtered from \(originalCount))")
#endif

        let dayProgress = mapDayProgress(rows: rows, dayKeys: dayKeysToEnsure)
        var window: [String: Double] = [:]
        for progress in dayProgress {
            window[progress.dayKey] = progress.fraction
        }
#if DEBUG
        dayProgress.forEach {
            print("[Gauge] \($0.dayKey) total=\($0.total) completed=\($0.completed) fraction=\(String(format: "%.2f", $0.fraction))")
        }
#endif

        // Build bundle for selected date
        let selectedKey = Self.dayKey(date)
        let dayRows = rows.filter { $0.day_key == selectedKey }
        let instances = try await mapRowsToInstances(dayRows, selectedDate: date)

        // Classify for legacy view model; UI merges into "In Progress"
        // Only today's items can be "now". Past/future days stay in "upcoming" for backfill.
        let isToday = Date.tv_calendar.isDateInToday(date)
        let now: [HabitInstance]
        let upcoming: [HabitInstance]
        if isToday {
            let active = instances.filter { !$0.completed && ( $0.startAt != nil || $0.type == .track ) }
            now = active
            upcoming = instances.filter { !$0.completed && !active.contains($0) }
        } else {
            now = []
            upcoming = instances.filter { !$0.completed }
        }
        let completed = instances.filter { $0.completed }
#if DEBUG
        print("[SupabaseHabitsFeedService] mapped for \(selectedKey): now=\(now.count) upcoming=\(upcoming.count) completed=\(completed.count)")
#endif

        let bundle = HabitDayBundle(dateKey: selectedKey, now: now, upcoming: upcoming, completed: completed, windowStats: window)
        return (bundle, dayProgress)
    }

    func start(habitId: UUID, date: Date) async throws {
        // Ensure occurrence exists and set start_at if missing
        guard let _ = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let dayKey = Self.dayKey(date)
        // Prefer RPC (server-side upsert) with safe fallback
        struct StartOccParams: Encodable { let habit_id: String; let day_key: String; let start_at: String }
        let params = StartOccParams(habit_id: habitId.uuidString, day_key: dayKey, start_at: ISO8601DateFormatter().string(from: Date()))
        do {
            _ = try await client.rpc("start_habit_occurrence", params: params).execute()
        } catch {
            // Fallback to client upsert
            let occId = try await fetchOccurrenceId(habitId: habitId, dayKey: dayKey)
            if let id = occId {
                _ = try await client.from("habit_occurrences")
                    .update(["start_at": params.start_at])
                    .eq("id", value: id.uuidString)
                    .execute()
            } else {
                struct InsertOcc: Encodable { let habit_id: String; let day_key: String; let start_at: String }
                _ = try await client.from("habit_occurrences").insert(InsertOcc(habit_id: params.habit_id, day_key: params.day_key, start_at: params.start_at)).execute()
            }
        }
    }

    func complete(habitId: UUID, date: Date) async throws -> HabitCompletion {
        guard let _ = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let dayKey = Self.dayKey(date)
        let occUUID = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        // Upsert progress as completed; use percent=100 as generic completion marker
        // Prefer RPC to upsert progress
        struct UpsertProgParams: Encodable { let habit_id: String; let day_key: String; let value: Double; let unit: String; let completed: Bool }
        do {
            let params = UpsertProgParams(habit_id: habitId.uuidString, day_key: dayKey, value: 100, unit: "percent", completed: true)
            _ = try await client.rpc("upsert_habit_progress", params: params).execute()
        } catch {
            if let existing = try await fetchProgressId(occurrenceId: occUUID) {
                struct UpdateProg: Encodable { let value: Double?; let unit: String?; let completed: Bool?; let completed_at: String? }
                let payload = UpdateProg(value: 100, unit: "percent", completed: true, completed_at: ISO8601DateFormatter().string(from: Date()))
                _ = try await client.from("habit_progress")
                    .update(payload)
                    .eq("id", value: existing.uuidString)
                    .execute()
            } else {
                struct InsertProg: Encodable { let occurrence_id: String; let value: Double; let unit: String; let completed: Bool; let completed_at: String }
                let payload = InsertProg(occurrence_id: occUUID.uuidString, value: 100, unit: "percent", completed: true, completed_at: ISO8601DateFormatter().string(from: Date()))
                _ = try await client.from("habit_progress").insert(payload).execute()
            }
        }
        return HabitCompletion(id: UUID(), habitId: habitId, dateKey: dayKey, completedAt: Date())
    }

    func setTrackProgress(habitId: UUID, date: Date, ratio: Double) async throws {
        // Map ratio to reps using goal from habit_track_goal if available
        let dayKey = Self.dayKey(date)
        let occId = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        let totalGoal = try await fetchTrackGoalTotal(habitId: habitId) ?? 1
        let clamped = max(0.0, min(1.0, ratio))
        let done = Int((Double(totalGoal) * clamped).rounded())
        // Prefer RPC with fallback to direct upsert
        do {
            struct UpsertProgParams: Encodable { let habit_id: String; let day_key: String; let value: Double; let unit: String; let completed: Bool }
            let params = UpsertProgParams(habit_id: habitId.uuidString, day_key: dayKey, value: Double(done), unit: "reps", completed: done >= totalGoal)
            _ = try await client.rpc("upsert_habit_progress", params: params).execute()
        } catch {
            if let progId = try await fetchProgressId(occurrenceId: occId) {
                struct UpdateProg: Encodable { let value: Double?; let unit: String?; let completed: Bool?; let completed_at: String? }
                let completedAt = (done >= totalGoal) ? ISO8601DateFormatter().string(from: Date()) : nil
                let payload = UpdateProg(value: Double(done), unit: "reps", completed: (done >= totalGoal), completed_at: completedAt)
                _ = try await client.from("habit_progress").update(payload).eq("id", value: progId.uuidString).execute()
            } else {
                struct InsertProg: Encodable { let occurrence_id: String; let value: Double; let unit: String; let completed: Bool; let completed_at: String? }
                let completedAt = (done >= totalGoal) ? ISO8601DateFormatter().string(from: Date()) : nil
                let payload = InsertProg(occurrence_id: occId.uuidString, value: Double(done), unit: "reps", completed: (done >= totalGoal), completed_at: completedAt)
                _ = try await client.from("habit_progress").insert(payload).execute()
            }
        }
    }

    // MARK: - Mapping helpers

    private struct InProgressRow: Decodable {
        let habit_id: UUID
        let user_id: UUID
        let title: String?
        let emoji: String?
        let habit_type: String?
        let timezone: String?
        let day_key: String
        let start_at: Date?
        let end_at: Date?
        let value: Double?
        let unit: String?
        let completed: Bool?
        let completed_at: Date?
    }

    /// Filters raw `v_habits_in_progress` rows so that only days that match
    /// each habit's recurrence rules are included. This provides a safety net
    /// on top of the SQL view and guarantees that, for example, a "Sunday only"
    /// habit will never appear on Monday in the app even if extra rows exist.
    private func filterRowsByRecurrence(_ rows: [InProgressRow], userId: UUID) async throws -> [InProgressRow] {
        guard !rows.isEmpty else { return [] }

        let metas = try await fetchUserHabitRecurrenceMeta(userId: userId)
        guard !metas.isEmpty else { return rows }

        let explicitDaysByHabit = try await fetchRecurrenceDaysMap(habitIds: metas.map(\.id))

        var allowedDaysByHabit: [UUID: Set<Int16>] = [:]
        for meta in metas {
            let explicit = explicitDaysByHabit[meta.id] ?? []
            let days = explicit.isEmpty ? Self.defaultDays(for: meta.frequency) : explicit
            allowedDaysByHabit[meta.id] = Set(days)
        }

        var weekdayByKey: [String: Int16] = [:]
        func weekday(for key: String) -> Int16? {
            if let cached = weekdayByKey[key] { return cached }
            guard let value = Self.weekdayForDayKey(key) else { return nil }
            weekdayByKey[key] = value
            return value
        }

        let metaByHabit = Dictionary(uniqueKeysWithValues: metas.map { ($0.id, $0) })

        return rows.filter { row in
            guard let meta = metaByHabit[row.habit_id] else { return true }
            // Never show a habit before its first calendar day (derived from created_at).
            if let minKey = meta.firstDayKey, row.day_key < minKey {
                return false
            }
            guard let weekday = weekday(for: row.day_key) else { return true }
            guard let allowed = allowedDaysByHabit[row.habit_id] else { return true }
            return allowed.contains(weekday)
        }
    }

    private func mapRowsToInstances(_ rows: [InProgressRow], selectedDate: Date) async throws -> [HabitInstance] {
        if rows.isEmpty { return [] }
        let habitIds = Array(Set(rows.map { $0.habit_id }))
        async let goalsAsync = fetchTrackGoalsMap(habitIds: habitIds)
        async let timersAsync = fetchTimersMap(habitIds: habitIds)
        async let schedulesAsync = fetchScheduleWindowsMap(habitIds: habitIds)
        async let visionGroupsAsync = fetchHabitVisionGroupMap(habitIds: habitIds)
        let (goals, timers, schedules, visionGroups) = try await (goalsAsync, timersAsync, schedulesAsync, visionGroupsAsync)

        let isViewingToday = Date.tv_calendar.isDateInToday(selectedDate)
        var autoStartRequests: [AutoStartRequest] = []

        let mapped = rows.map { r -> HabitInstance in
            let type = HabitType(rawValue: r.habit_type ?? "") ?? .schedule
            let name = (r.title?.isEmpty == false ? r.title! : "")
            let emoji = r.emoji ?? ""
            let timezone = TimeZone(identifier: r.timezone ?? "") ?? TimeZone.current
            var startAt = r.start_at
            var endAt = r.end_at
            let isCompleted = r.completed ?? false
            let dayStart = Self.localDayStart(for: selectedDate, timezone: timezone)
            let visionGroupId = visionGroups[r.habit_id] ?? nil

            let progress: HabitProgress = {
                switch type {
                case .track:
                    let total = goals[r.habit_id] ?? 1
                    let done = Int((r.value ?? 0).rounded())
                    return .reps(done: max(0, min(total, done)), total: total)
                case .timer:
                    let total = timers[r.habit_id] ?? 0
                    let progressed = Int((r.value ?? 0).rounded())
                    let remaining = max(0, total - progressed)
                    return .time(total: TimeInterval(total), remaining: TimeInterval(remaining))
                case .schedule:
                    guard let window = schedules[r.habit_id],
                          let dayMidnight = dayStart else {
                        let done = isCompleted ? 1 : 0
                        return .reps(done: done, total: 1)
                    }
                    let startDate = dayMidnight.addingTimeInterval(TimeInterval(window.fromSeconds))
                    var endDate = dayMidnight.addingTimeInterval(TimeInterval(window.toSeconds))
                    if endDate <= startDate {
                        endDate = startDate.addingTimeInterval(60) // enforce minimum duration
                    }
                    if startAt == nil && isViewingToday && !isCompleted {
                        let now = Date()
                        if now >= startDate && now < endDate {
                            startAt = startDate
                            autoStartRequests.append(.init(habitId: r.habit_id, dayKey: r.day_key, startAt: startDate))
                        }
                    }
                    let total = endDate.timeIntervalSince(startDate)
                    let now = Date()
                    let remaining: TimeInterval
                    if now < startDate {
                        remaining = total
                    } else if now >= endDate {
                        remaining = 0
                    } else {
                        remaining = endDate.timeIntervalSince(now)
                    }
                    if endAt == nil {
                        endAt = endDate
                    }
                    return .time(total: total, remaining: remaining)
                }
            }()
            return HabitInstance(
                id: r.habit_id,
                visionGroupId: visionGroupId,
                name: name,
                emoji: emoji,
                type: type,
                startAt: startAt,
                endAt: endAt,
                progress: progress,
                completed: isCompleted,
                friends: []
            )
        }.sorted { (a, b) in
            switch (a.startAt, b.startAt) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.name < b.name
            }
        }

        if !autoStartRequests.isEmpty {
            scheduleAutoStart(autoStartRequests)
        }

        return mapped
    }

    private func mapDayProgress(rows: [InProgressRow], dayKeys: [String]) -> [DayProgress] {
        let grouped = Dictionary(grouping: rows, by: { $0.day_key })
        return dayKeys.map { key in
            let items = grouped[key] ?? []
            let total = items.count
            let completed = items.filter { $0.completed ?? false }.count
            return DayProgress(dayKey: key, total: total, completed: completed)
        }
    }

    private func queryInProgressRows(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [InProgressRow] {
        let res = try await client
            .from("v_habits_in_progress")
            .select()
            .eq("user_id", value: userId.uuidString)
            .gte("day_key", value: fromDayKey)
            .lte("day_key", value: toDayKey)
            .order("day_key", ascending: true)
            .order("start_at", ascending: true, nullsFirst: true)
            .execute()
#if DEBUG
        if let raw = String(data: res.data, encoding: .utf8) {
            print("[SupabaseHabitsFeedService] queryInProgressRows raw=\(raw)")
        }
#endif
        let dec = JSONDecoder.tv()
        dec.dateDecodingStrategy = .tv_iso8601Compatible
        return try dec.decode([InProgressRow].self, from: res.data)
    }

    private func fetchTrackGoalsMap(habitIds: [UUID]) async throws -> [UUID: Int] {
        if habitIds.isEmpty { return [:] }
        let res = try await client
            .from("habit_track_goal")
            .select("habit_id,goal_value")
            .in("habit_id", values: habitIds.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let habit_id: UUID; let goal_value: Int }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        return Dictionary(uniqueKeysWithValues: arr.map { ($0.habit_id, $0.goal_value) })
    }

    private func fetchTimersMap(habitIds: [UUID]) async throws -> [UUID: Int] {
        if habitIds.isEmpty { return [:] }
        let res = try await client
            .from("habit_timer")
            .select("habit_id,duration_seconds")
            .in("habit_id", values: habitIds.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let habit_id: UUID; let duration_seconds: Int }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        return Dictionary(uniqueKeysWithValues: arr.map { ($0.habit_id, $0.duration_seconds) })
    }

    private func fetchHabitVisionGroupMap(habitIds: [UUID]) async throws -> [UUID: UUID?] {
        if habitIds.isEmpty { return [:] }
        let res = try await client
            .from("habits")
            .select("id,vision_group_id")
            .in("id", values: habitIds.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let id: UUID; let vision_group_id: UUID? }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        return Dictionary(uniqueKeysWithValues: arr.map { ($0.id, $0.vision_group_id) })
    }

    private struct ScheduleWindow {
        let fromSeconds: Int
        let toSeconds: Int
    }

    private func fetchScheduleWindowsMap(habitIds: [UUID]) async throws -> [UUID: ScheduleWindow] {
        if habitIds.isEmpty { return [:] }
        let res = try await client
            .from("habit_schedule")
            .select("habit_id,from_time,to_time")
            .in("habit_id", values: habitIds.map { $0.uuidString })
            .execute()
        struct Row: Decodable {
            let habit_id: UUID
            let from_time: String
            let to_time: String
        }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        var map: [UUID: ScheduleWindow] = [:]
        for row in arr {
            guard let from = Self.secondsSinceMidnight(row.from_time),
                  let to = Self.secondsSinceMidnight(row.to_time) else { continue }
            map[row.habit_id] = ScheduleWindow(fromSeconds: from, toSeconds: to)
        }
        return map
    }

    private func scheduleAutoStart(_ requests: [AutoStartRequest]) {
        guard !requests.isEmpty else { return }
        Task.detached { [weak self] in
            guard let self else { return }
            for req in requests {
                let key = "\(req.habitId.uuidString)|\(req.dayKey)"
                let allowed = await self.scheduleAutoStartBuffer.begin(key: key)
                guard allowed else { continue }
                do {
                    try await self.persistScheduleStart(for: req)
                } catch {
#if DEBUG
                    print("❌ [SupabaseHabitsFeedService] auto-start failed habitId=\(req.habitId) error=\(error)")
#endif
                }
                await self.scheduleAutoStartBuffer.finish(key: key)
            }
        }
    }

    private func persistScheduleStart(for request: AutoStartRequest) async throws {
        struct StartOccParams: Encodable { let habit_id: String; let day_key: String; let start_at: String }
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        let normalizedKey = Self.sanitizeDayKey(request.dayKey)
        let params = StartOccParams(
            habit_id: request.habitId.uuidString,
            day_key: normalizedKey,
            start_at: formatter.string(from: request.startAt)
        )
        do {
            _ = try await client.rpc("start_habit_occurrence", params: params).execute()
        } catch {
            // fallback to direct update/insertion
            let occId = try await fetchOccurrenceId(habitId: request.habitId, dayKey: normalizedKey)
            if let existingId = occId {
                _ = try await client.from("habit_occurrences")
                    .update(["start_at": params.start_at])
                    .eq("id", value: existingId.uuidString)
                    .execute()
            } else {
                struct InsertOcc: Encodable { let habit_id: String; let day_key: String; let start_at: String }
                _ = try await client.from("habit_occurrences")
                    .insert(InsertOcc(habit_id: request.habitId.uuidString, day_key: normalizedKey, start_at: params.start_at))
                    .execute()
            }
        }
    }

    private static func secondsSinceMidnight(_ time: String) -> Int? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        let hour = parts[0]
        let minute = parts[1]
        let second = parts.count > 2 ? parts[2] : 0
        return hour * 3600 + minute * 60 + second
    }

    private func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        let normalizedKey = Self.sanitizeDayKey(dayKey)
        let res = try await client.from("habit_occurrences")
            .select("id")
            .eq("habit_id", value: habitId.uuidString)
            .eq("day_key", value: normalizedKey)
            .limit(1)
            .execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }

    private func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID {
        let normalizedKey = Self.sanitizeDayKey(dayKey)
        if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.uuidString, day_key: normalizedKey)
        let res = try await client.from("habit_occurrences").insert(payload).select("id").single().execute()
        struct Row: Decodable { let id: UUID }
        return try JSONDecoder.tv().decode(Row.self, from: res.data).id
    }

    private func fetchProgressId(occurrenceId: UUID) async throws -> UUID? {
        let res = try await client.from("habit_progress").select("id").eq("occurrence_id", value: occurrenceId.uuidString).limit(1).execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }

    private func fetchTrackGoalTotal(habitId: UUID) async throws -> Int? {
        let res = try await client.from("habit_track_goal").select("goal_value").eq("habit_id", value: habitId.uuidString).single().execute()
        struct Row: Decodable { let goal_value: Int }
        return try? JSONDecoder.tv().decode(Row.self, from: res.data).goal_value
    }

    // Lightweight recurrence metadata needed to decide which habits belong on
    // which days in the calendar window.
    private struct HabitRecurrenceMeta {
        let id: UUID
        let frequency: DBFrequencyType
        /// First calendar day this habit should be shown on (derived from
        /// `created_at` in the user's local calendar). When nil, the habit is
        /// treated as always active.
        let firstDayKey: String?
    }

    /// Fetches the list of habits for the current user along with their
    /// `frequency_type`, used to derive default recurrence days.
    private func fetchUserHabitRecurrenceMeta(userId: UUID) async throws -> [HabitRecurrenceMeta] {
        let res = try await client
            .from("habits")
            .select("id,frequency_type,created_at")
            .eq("user_id", value: userId.uuidString)
            .execute()
        struct Row: Decodable {
            let id: UUID
            let frequency_type: DBFrequencyType
            let created_at: Date?
        }
        let dec = JSONDecoder.tv()
        let arr = try dec.decode([Row].self, from: res.data)
        return arr.map { row in
            let firstKey = row.created_at.map { $0.tv_dayKey() }
            return HabitRecurrenceMeta(id: row.id, frequency: row.frequency_type, firstDayKey: firstKey)
        }
    }

    /// Returns explicit recurrence days for each habit (if any), keyed by habit id.
    private func fetchRecurrenceDaysMap(habitIds: [UUID]) async throws -> [UUID: [Int16]] {
        if habitIds.isEmpty { return [:] }
        let res = try await client
            .from("habit_recurrence_days")
            .select("habit_id,dow")
            .in("habit_id", values: habitIds.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let habit_id: UUID; let dow: Int16 }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        var map: [UUID: [Int16]] = [:]
        for row in arr {
            map[row.habit_id, default: []].append(row.dow)
        }
        return map
    }

    /// Mirrors `HabitDetailViewModel.defaultDays(for:)` but uses the strongly
    /// typed `DBFrequencyType`. When no explicit days are stored we:
    /// - `weekdays` → Mon–Fri
    /// - `weekends` → Sat–Sun
    /// - everything else (daily/weekly/custom/none) → all 7 days.
    private static func defaultDays(for frequency: DBFrequencyType) -> [Int16] {
        switch frequency {
        case .weekdays:
            return [1, 2, 3, 4, 5]
        case .weekends:
            return [6, 7]
        default:
            return Array(1...7).map(Int16.init)
        }
    }

    /// Parses a `yyyy-MM-dd` day_key and returns its day-of-week in the same
    /// semantics used by recurrence (`1=Mon … 7=Sun`) in the user's calendar.
    private static func weekdayForDayKey(_ key: String) -> Int16? {
        guard isValidDayKey(key) else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = Date.tv_calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Date.tv_calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: key) else { return nil }
        let cal = Date.tv_calendar
        let weekday = cal.component(.weekday, from: date) // 1=Sun ... 7=Sat
        let iso = (weekday == 1) ? 7 : weekday - 1       // 1=Mon ... 7=Sun
        return Int16(iso)
    }

    private func ensureOccurrencesForHabits(userId: UUID, dayKeys: [String]) async throws {
        let normalizedKeys = Self.normalizeDayKeys(dayKeys)
        guard !normalizedKeys.isEmpty else { return }
#if DEBUG
        Self.assertValidDayKeys(normalizedKeys)
#endif
        // Fetch minimal recurrence metadata once for all of the user's habits,
        // then decide per-day which habits should actually have an occurrence.
        let metas = try await fetchUserHabitRecurrenceMeta(userId: userId)
        guard !metas.isEmpty else { return }
        let habitIds = metas.map(\.id)

        let explicitDaysByHabit = try await fetchRecurrenceDaysMap(habitIds: habitIds)

        // Resolve the final set of days-of-week (1=Mon…7=Sun) each habit should
        // appear on. When no explicit days exist, fall back to defaults based
        // on the stored frequency_type (e.g. weekdays/weekends/daily).
        var allowedDaysByHabit: [UUID: Set<Int16>] = [:]
        for meta in metas {
            let explicit = explicitDaysByHabit[meta.id] ?? []
            let days = explicit.isEmpty ? Self.defaultDays(for: meta.frequency) : explicit
            allowedDaysByHabit[meta.id] = Set(days)
        }

        // Cache weekday for each day_key so we don't repeatedly parse dates.
        var weekdayByKey: [String: Int16] = [:]
        for key in normalizedKeys {
            if let dow = Self.weekdayForDayKey(key) {
                weekdayByKey[key] = dow
            }
        }

        // Earliest calendar day that each habit should be visible on.
        var firstDayKeyByHabit: [UUID: String] = [:]
        for meta in metas {
            if let key = meta.firstDayKey {
                firstDayKeyByHabit[meta.id] = key
            }
        }

        guard !habitIds.isEmpty else { return }
#if DEBUG
        print("[SupabaseHabitsFeedService] ensuring occurrences for \(habitIds.count) habits on keys \(normalizedKeys)")
#endif
        for rawKey in normalizedKeys {
            let key = Self.sanitizeDayKey(rawKey)
            guard let weekday = weekdayByKey[key] else { continue }

            // Only consider habits that are scheduled for this specific weekday.
            let scheduledHabits: [UUID] = habitIds.filter { id in
                if let minKey = firstDayKeyByHabit[id], key < minKey {
                    return false
                }
                guard let days = allowedDaysByHabit[id] else { return true }
                return days.contains(weekday)
            }
            guard !scheduledHabits.isEmpty else { continue }

            let (missing, cached) = await occurrenceCache.missingHabits(for: key, allHabits: scheduledHabits)
            guard !missing.isEmpty else { continue }
#if DEBUG
            print("[SupabaseHabitsFeedService] key=\(key) missingHabitCount=\(missing.count)")
#endif
            var updated = cached
            for habitId in missing {
                do {
                    _ = try await ensureOccurrence(habitId: habitId, dayKey: key)
                    updated.insert(habitId)
                } catch {
#if DEBUG
                    print("❌ [SupabaseHabitsFeedService] ensureOccurrence failed habitId=\(habitId) dayKey=\(key) error=\(error)")
#endif
                    throw error
                }
            }
            await occurrenceCache.store(updated, for: key)
        }
    }

    private static func dayKey(_ date: Date) -> String {
        // Use the same local calendar semantics as the rest of the app so that
        // backend day_keys line up with what the user sees in the UI.
        return date.tv_dayKey()
    }

    private static func normalizeDayKeys(_ keys: [String]) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for key in keys {
            let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            guard isValidDayKey(trimmed) else {
                assertionFailure("Invalid day key format encountered: \(key)")
                continue
            }
            if seen.insert(trimmed).inserted {
                ordered.append(trimmed)
            }
        }
        return ordered
    }

    private static func sanitizeDayKey(_ key: String) -> String {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidDayKey(trimmed) else {
            assertionFailure("Invalid day key format encountered: \(key)")
            return trimmed
        }
        return trimmed
    }

    private static func isValidDayKey(_ key: String) -> Bool {
        guard key.count == 10 else { return false }
        return key.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
    }

#if DEBUG
    private static func assertValidDayKeys(_ keys: [String]) {
        assert(!keys.isEmpty, "dayKeys must not be empty")
        for key in keys {
            assert(isValidDayKey(key), "dayKeys must be yyyy-MM-dd; got \(key)")
        }
    }
#endif
}

private actor OccurrenceCache {
    private var storage: [String: Set<UUID>] = [:]

    func missingHabits(for key: String, allHabits: [UUID]) -> (missing: [UUID], cached: Set<UUID>) {
        let current = storage[key] ?? Set<UUID>()
        guard !current.isEmpty else {
            return (allHabits, current)
        }
        let missing = allHabits.filter { !current.contains($0) }
        return (missing, current)
    }

    func store(_ set: Set<UUID>, for key: String) {
        storage[key] = set
    }

    func clear() {
        storage.removeAll()
    }
}

private struct AutoStartRequest {
    let habitId: UUID
    let dayKey: String
    let startAt: Date
}

private actor ScheduleAutoActionBuffer {
    private var inFlight: Set<String> = []

    func begin(key: String) -> Bool {
        if inFlight.contains(key) { return false }
        inFlight.insert(key)
        return true
    }

    func finish(key: String) {
        inFlight.remove(key)
    }
}

extension SupabaseHabitsFeedService {
    private static func localDayStart(for date: Date, timezone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timezone
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return calendar.date(from: comps)
    }
}

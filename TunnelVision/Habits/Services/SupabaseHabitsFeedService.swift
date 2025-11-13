import Foundation
import Supabase

// MARK: - Supabase-backed implementation for Habits screen

final class SupabaseHabitsFeedService: HabitsFeedService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    private let calendar = Date.tv_calendar
    private let occurrenceCache = OccurrenceCache()

    init(client: SupabaseClient? = nil, getCurrentUserId: (() -> UUID?)? = nil) {
        let mgr = SupabaseManager.shared
        self.client = client ?? mgr.client
        self.getCurrentUserId = getCurrentUserId ?? { SupabaseManager.shared.currentUser?.id }
    }

    // MARK: Public API

    func loadDay(date: Date) async throws -> HabitDayBundle {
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
        let rows = try await queryInProgressRows(userId: userId, fromDayKey: fromKey, toDayKey: toKey)
#if DEBUG
        print("[SupabaseHabitsFeedService] loadDay date=\(date) rows=\(rows.count)")
#endif

        // Compute window stats (per day completion ratio)
        var window: [String: Double] = [:]
        let groupedByDay = Dictionary(grouping: rows, by: { $0.day_key })
        for (dk, arr) in groupedByDay {
            let total = arr.count
            let completed = arr.filter { $0.completed ?? false }.count
            window[dk] = total > 0 ? Double(completed) / Double(total) : 0
        }
        // Ensure all 7 days exist in map (fill 0s if missing)
        for i in 0..<7 { if let d = cal.date(byAdding: .day, value: i, to: startOfWeek) { window[Self.dayKey(d)] = window[Self.dayKey(d)] ?? 0 } }

        // Build bundle for selected date
        let selectedKey = Self.dayKey(date)
        let dayRows = rows.filter { $0.day_key == selectedKey }
        let instances = try await mapRowsToInstances(dayRows)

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

        return HabitDayBundle(dateKey: selectedKey, now: now, upcoming: upcoming, completed: completed, windowStats: window)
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

    private func mapRowsToInstances(_ rows: [InProgressRow]) async throws -> [HabitInstance] {
        if rows.isEmpty { return [] }
        let habitIds = Array(Set(rows.map { $0.habit_id }))
        let goals = try await fetchTrackGoalsMap(habitIds: habitIds)
        let timers = try await fetchTimersMap(habitIds: habitIds)

        return rows.map { r in
            let type = HabitType(rawValue: r.habit_type ?? "") ?? .schedule
            let name = (r.title?.isEmpty == false ? r.title! : "")
            let emoji = r.emoji ?? ""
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
                    // Use 0/1 as a simple completion meter
                    let done = (r.completed ?? false) ? 1 : 0
                    return .reps(done: done, total: 1)
                }
            }()
            return HabitInstance(
                id: r.habit_id,
                name: name,
                emoji: emoji,
                type: type,
                startAt: r.start_at,
                endAt: r.end_at,
                progress: progress,
                completed: r.completed ?? false,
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

    private func fetchUserHabitIds(userId: UUID) async throws -> [UUID] {
        let res = try await client
            .from("habits")
            .select("id")
            .eq("user_id", value: userId.uuidString)
            .execute()
        struct Row: Decodable { let id: UUID }
        return try JSONDecoder.tv().decode([Row].self, from: res.data).map(\.id)
    }

    private func ensureOccurrencesForHabits(userId: UUID, dayKeys: [String]) async throws {
        let normalizedKeys = Self.normalizeDayKeys(dayKeys)
        guard !normalizedKeys.isEmpty else { return }
#if DEBUG
        Self.assertValidDayKeys(normalizedKeys)
#endif
        let fetched = try await fetchUserHabitIds(userId: userId)
        let habitIds = Array(Set(fetched))
        guard !habitIds.isEmpty else { return }
#if DEBUG
        print("[SupabaseHabitsFeedService] ensuring occurrences for \(habitIds.count) habits on keys \(normalizedKeys)")
#endif
        for rawKey in normalizedKeys {
            let key = Self.sanitizeDayKey(rawKey)
            let (missing, cached) = await occurrenceCache.missingHabits(for: key, allHabits: habitIds)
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
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let normalizedDate = calendar.date(from: components) ?? date
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: normalizedDate)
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

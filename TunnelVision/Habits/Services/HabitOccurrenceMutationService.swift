import Foundation
import Supabase

// MARK: - Protocol

protocol HabitOccurrenceMutationServiceType {
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func skip(habitId: UUID, date: Date) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
}

// MARK: - Implementation

final class HabitOccurrenceMutationService: HabitOccurrenceMutationServiceType {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?
    private var timezoneCache: [UUID: TimeZone] = [:]

    init(
        client: SupabaseClient = SupabaseManager.shared.client,
        getCurrentUserId: @escaping () -> UUID? = { SupabaseManager.shared.currentUser?.id }
    ) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    // MARK: - Start

    func start(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }
        let tz = try await habitTimezone(for: habitId)
        let dayKey = DayKeyUtils.dayKey(date, timeZone: tz)
        let now = Date()
        let startAt = HabitDateFormatter.iso8601.string(from: now)
        
        // For schedule habits, calculate end_at based on scheduled end time
        let endAt = await calculateScheduledEndTime(habitId: habitId, date: date, timezone: tz)

        HabitLogger.debug("start: habitId=\(habitId), dayKey=\(dayKey), endAt=\(endAt ?? "nil")")

        // Use atomic CAS RPC if etag provided, fall back to legacy on failure
        if let etag = ifUnchangedSince {
            do {
                let result = try await callStartCAS(habitId: habitId, dayKey: dayKey, startAt: startAt, ifMatch: etag)
                HabitLogger.debug("start CAS result: \(result)")
                if result == "conflict" { throw ServiceError.conflict }
                // Also set end_at if available (CAS doesn't handle this yet)
                if let endAt = endAt {
                    try await updateOccurrenceEndAt(habitId: habitId, dayKey: dayKey, endAt: endAt)
                }
                return
            } catch ServiceError.conflict {
                throw ServiceError.conflict
            } catch {
                HabitLogger.warn("start CAS failed, falling back to legacy: \(error.localizedDescription)")
                // Fall through to legacy path
            }
        }

        // Legacy path without CAS
        // The old RPC has an ambiguous habit_id reference; go straight to fallback to avoid noisy warnings.
        do {
            try await startFallback(habitId: habitId, dayKey: dayKey, startAt: startAt, endAt: endAt)
        } catch {
            HabitLogger.error("start fallback failed: \(error.localizedDescription)")
            throw error
        }
    }

    // MARK: - Complete

    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws -> HabitCompletion {
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }
        let tz = try await habitTimezone(for: habitId)
        let dayKey = DayKeyUtils.dayKey(date, timeZone: tz)

        // Use atomic CAS RPC if etag provided, fall back to legacy on failure
        if let etag = ifUnchangedSince {
            do {
                let result = try await callProgressCAS(
                    habitId: habitId, dayKey: dayKey, value: 100, unit: "percent", completed: true, ifMatch: etag
                )
                HabitLogger.debug("complete CAS result: \(result)")
                if result == "conflict" { throw ServiceError.conflict }
                return HabitCompletion(id: UUID(), habitId: habitId, dateKey: dayKey, completedAt: Date())
            } catch ServiceError.conflict {
                throw ServiceError.conflict
            } catch {
                HabitLogger.warn("complete CAS failed, falling back to legacy: \(error.localizedDescription)")
                // Fall through to legacy path
            }
        }

        // Legacy path
        struct UpsertProgParams: Encodable {
            let p_habit_id: String; let p_day_key: String; let p_value: Double; let p_unit: String; let p_completed: Bool
        }
        do {
            let params = UpsertProgParams(p_habit_id: habitId.uuidString.lowercased(), p_day_key: dayKey, p_value: 100, p_unit: "percent", p_completed: true)
            _ = try await client.rpc("upsert_habit_progress", params: params).execute()
        } catch {
            try await completeFallback(habitId: habitId, dayKey: dayKey)
        }
        return HabitCompletion(id: UUID(), habitId: habitId, dateKey: dayKey, completedAt: Date())
    }

    // MARK: - Uncomplete

    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }
        let tz = try await habitTimezone(for: habitId)
        let dayKey = DayKeyUtils.dayKey(date, timeZone: tz)

        // Use atomic CAS RPC if etag provided, fall back to legacy on failure
        var usedCAS = false
        if let etag = ifUnchangedSince {
            do {
                let result = try await callUncompleteCAS(habitId: habitId, dayKey: dayKey, ifMatch: etag)
                HabitLogger.debug("uncomplete CAS result: \(result)")
                if result == "conflict" { throw ServiceError.conflict }
                usedCAS = true
            } catch ServiceError.conflict {
                throw ServiceError.conflict
            } catch {
                HabitLogger.warn("uncomplete CAS failed, falling back to legacy: \(error.localizedDescription)")
                // Fall through to legacy path
            }
        }

        // Get occurrence ID for clearing start_at/end_at
        let occUUID = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        
        // If CAS wasn't used, also reset progress via legacy path
        if !usedCAS {
            if let progId = try await fetchProgressId(occurrenceId: occUUID) {
                struct UpdateProg: Encodable { let value: Double; let unit: String; let completed: Bool; let is_skipped: Bool; let completed_at: String? }
                let payload = UpdateProg(value: 0, unit: "percent", completed: false, is_skipped: false, completed_at: nil)
                _ = try await client.from("habit_progress").update(payload).eq("id", value: progId.uuidString).execute()
            }
        }
        
        // ALWAYS clear both start_at and end_at to fully reset the occurrence
        // This is needed for schedule/timer habits to properly reset their state
        struct ClearOccurrence: Encodable {
            let start_at: AnyJSON
            let end_at: AnyJSON
        }
        _ = try await client.from("habit_occurrences")
            .update(ClearOccurrence(start_at: .null, end_at: .null))
            .eq("id", value: occUUID.uuidString)
            .execute()
        HabitLogger.debug("uncomplete: cleared for \(occUUID)")
    }

    // MARK: - Skip
    
    func skip(habitId: UUID, date: Date) async throws {
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }
        let tz = try await habitTimezone(for: habitId)
        let dayKey = DayKeyUtils.dayKey(date, timeZone: tz)
        
        HabitLogger.debug("skip: habitId=\(habitId), dayKey=\(dayKey)")
        
        // Ensure occurrence exists
        let occId = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        
        // Update or insert progress with is_skipped = true, completed = false
        // Note: This requires the is_skipped column in habit_progress table
        if let progId = try await fetchProgressId(occurrenceId: occId) {
            struct UpdateProg: Encodable {
                let completed: Bool
                let is_skipped: Bool
                let completed_at: String?
            }
            let payload = UpdateProg(completed: false, is_skipped: true, completed_at: nil)
            _ = try await client.from("habit_progress")
                .update(payload)
                .eq("id", value: progId.uuidString)
                .execute()
        } else {
            struct InsertProg: Encodable {
                let occurrence_id: String
                let value: Double
                let unit: String
                let completed: Bool
                let is_skipped: Bool
            }
            let payload = InsertProg(
                occurrence_id: occId.uuidString,
                value: 0,
                unit: "percent",
                completed: false,
                is_skipped: true
            )
            _ = try await client.from("habit_progress").insert(payload).execute()
        }
        
        HabitLogger.debug("skip: marked habit \(habitId) as skipped for \(dayKey)")
    }

    // MARK: - Set Track Progress

    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date? = nil) async throws {
        let tz = try await habitTimezone(for: habitId)
        let dayKey = DayKeyUtils.dayKey(date, timeZone: tz)
        let totalGoal = try await fetchTrackGoalTotal(habitId: habitId) ?? 1
        let clamped = max(0.0, min(1.0, ratio))
        let done = Int((Double(totalGoal) * clamped).rounded())
        let isComplete = done >= totalGoal

        // Use atomic CAS RPC if etag provided, fall back to legacy on failure
        if let etag = ifUnchangedSince {
            do {
                let result = try await callProgressCAS(
                    habitId: habitId, dayKey: dayKey, value: Double(done), unit: "reps", completed: isComplete, ifMatch: etag
                )
                HabitLogger.debug("setTrackProgress CAS result: \(result)")
                if result == "conflict" { throw ServiceError.conflict }
                // CAS doesn't clear is_skipped, so we must do it via direct update
                try await clearSkippedFlag(habitId: habitId, dayKey: dayKey)
                return
            } catch ServiceError.conflict {
                throw ServiceError.conflict
            } catch {
                HabitLogger.warn("setTrackProgress CAS failed, falling back to legacy: \(error.localizedDescription)")
                // Fall through to legacy path
            }
        }

        // Legacy path - always clears is_skipped when setting progress
        do {
            struct UpsertProgParams: Encodable { let p_habit_id: String; let p_day_key: String; let p_value: Double; let p_unit: String; let p_completed: Bool }
            let params = UpsertProgParams(p_habit_id: habitId.uuidString.lowercased(), p_day_key: dayKey, p_value: Double(done), p_unit: "reps", p_completed: isComplete)
            _ = try await client.rpc("upsert_habit_progress", params: params).execute()
            // RPC might not clear is_skipped, so clear it explicitly
            try await clearSkippedFlag(habitId: habitId, dayKey: dayKey)
        } catch {
            try await setTrackProgressFallback(habitId: habitId, dayKey: dayKey, done: done, isComplete: isComplete)
        }
    }
    
    /// Clears the is_skipped flag for an occurrence's progress
    private func clearSkippedFlag(habitId: UUID, dayKey: String) async throws {
        guard let occId = try await fetchOccurrenceId(habitId: habitId, dayKey: dayKey),
              let progId = try await fetchProgressId(occurrenceId: occId) else { return }
        
        struct ClearSkipped: Encodable { let is_skipped: Bool }
        _ = try await client.from("habit_progress")
            .update(ClearSkipped(is_skipped: false))
            .eq("id", value: progId.uuidString)
            .execute()
        HabitLogger.debug("setTrackProgress: cleared is_skipped flag for habit \(habitId)")
    }

    // MARK: - CAS RPC calls

    private func callStartCAS(habitId: UUID, dayKey: String, startAt: String, ifMatch: Date) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_start_at: String
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.uuidString,
            p_day_key: dayKey,
            p_start_at: startAt,
            p_if_match: HabitDateFormatter.iso8601.string(from: ifMatch)
        )
        let res = try await client.rpc("start_habit_occurrence_cas", params: params).execute()
        return parseRpcResult(res.data)
    }

    private func callProgressCAS(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, ifMatch: Date) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_value: Double
            let p_unit: String
            let p_completed: Bool
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.uuidString,
            p_day_key: dayKey,
            p_value: value,
            p_unit: unit,
            p_completed: completed,
            p_if_match: HabitDateFormatter.iso8601.string(from: ifMatch)
        )
        let res = try await client.rpc("upsert_habit_progress_cas", params: params).execute()
        return parseRpcResult(res.data)
    }

    private func callUncompleteCAS(habitId: UUID, dayKey: String, ifMatch: Date) async throws -> String {
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_if_match: String
        }
        let params = Params(
            p_habit_id: habitId.uuidString,
            p_day_key: dayKey,
            p_if_match: HabitDateFormatter.iso8601.string(from: ifMatch)
        )
        let res = try await client.rpc("uncomplete_habit_cas", params: params).execute()
        return parseRpcResult(res.data)
    }

    private func parseRpcResult(_ data: Data) -> String {
        // RPC returns text like "ok" or "conflict" as JSON string
        if let str = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .init(charactersIn: "\"")) {
            return str
        }
        return "ok"
    }

    // MARK: - Fallback helpers

    private func startFallback(habitId: UUID, dayKey: String, startAt: String, endAt: String?) async throws {
        let occId = try await fetchOccurrenceId(habitId: habitId, dayKey: dayKey)
        if let id = occId {
            // Update with both start_at and end_at if available
            if let endAt = endAt {
                struct UpdateOcc: Encodable { let start_at: String; let end_at: String }
                _ = try await client.from("habit_occurrences")
                    .update(UpdateOcc(start_at: startAt, end_at: endAt))
                    .eq("id", value: id.uuidString)
                    .execute()
            } else {
                _ = try await client.from("habit_occurrences")
                    .update(["start_at": startAt])
                    .eq("id", value: id.uuidString)
                    .execute()
            }
            
            // CRITICAL: Also reset progress to clear any stale completed state
            // This ensures starting after undo doesn't see completed=true from previous session
            if let progId = try await fetchProgressId(occurrenceId: id) {
                struct ResetProgress: Encodable {
                    let completed: Bool
                    let is_skipped: Bool
                    let completed_at: AnyJSON
                }
                let payload = ResetProgress(completed: false, is_skipped: false, completed_at: .null)
                _ = try await client.from("habit_progress")
                    .update(payload)
                    .eq("id", value: progId.uuidString)
                    .execute()
                HabitLogger.debug("start: reset progress completed=false for occurrence \(id)")
            }
        } else {
            if let endAt = endAt {
                struct InsertOcc: Encodable { let habit_id: String; let day_key: String; let start_at: String; let end_at: String }
                _ = try await client.from("habit_occurrences")
                    .insert(InsertOcc(habit_id: habitId.uuidString, day_key: dayKey, start_at: startAt, end_at: endAt))
                    .execute()
            } else {
                struct InsertOcc: Encodable { let habit_id: String; let day_key: String; let start_at: String }
                _ = try await client.from("habit_occurrences")
                    .insert(InsertOcc(habit_id: habitId.uuidString, day_key: dayKey, start_at: startAt))
                    .execute()
            }
        }
    }

    private func completeFallback(habitId: UUID, dayKey: String) async throws {
        let occUUID = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        if let existing = try await fetchProgressId(occurrenceId: occUUID) {
            struct UpdateProg: Encodable { let value: Double?; let unit: String?; let completed: Bool?; let completed_at: String? }
            let payload = UpdateProg(value: 100, unit: "percent", completed: true, completed_at: HabitDateFormatter.iso8601.string(from: Date()))
            _ = try await client.from("habit_progress").update(payload).eq("id", value: existing.uuidString).execute()
        } else {
            struct InsertProg: Encodable { let occurrence_id: String; let value: Double; let unit: String; let completed: Bool; let completed_at: String }
            let payload = InsertProg(occurrence_id: occUUID.uuidString, value: 100, unit: "percent", completed: true, completed_at: HabitDateFormatter.iso8601.string(from: Date()))
            _ = try await client.from("habit_progress").insert(payload).execute()
        }
    }

    private func setTrackProgressFallback(habitId: UUID, dayKey: String, done: Int, isComplete: Bool) async throws {
        let occId = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        if let progId = try await fetchProgressId(occurrenceId: occId) {
            // IMPORTANT: Also clear is_skipped when setting progress (handles undo of skipped habits)
            struct UpdateProg: Encodable { let value: Double?; let unit: String?; let completed: Bool?; let is_skipped: Bool; let completed_at: String? }
            let completedAt = isComplete ? HabitDateFormatter.iso8601.string(from: Date()) : nil
            let payload = UpdateProg(value: Double(done), unit: "reps", completed: isComplete, is_skipped: false, completed_at: completedAt)
            _ = try await client.from("habit_progress").update(payload).eq("id", value: progId.uuidString).execute()
        } else {
            struct InsertProg: Encodable { let occurrence_id: String; let value: Double; let unit: String; let completed: Bool; let is_skipped: Bool; let completed_at: String? }
            let completedAt = isComplete ? HabitDateFormatter.iso8601.string(from: Date()) : nil
            let payload = InsertProg(occurrence_id: occId.uuidString, value: Double(done), unit: "reps", completed: isComplete, is_skipped: false, completed_at: completedAt)
            _ = try await client.from("habit_progress").insert(payload).execute()
        }
    }

    // MARK: - Private helpers

    private func habitTimezone(for habitId: UUID) async throws -> TimeZone {
        if let cached = timezoneCache[habitId] { return cached }
        let res = try await client.from("habits").select("timezone").eq("id", value: habitId.uuidString).single().execute()
        struct Row: Decodable { let timezone: String? }
        let row = try JSONDecoder.tv().decode(Row.self, from: res.data)
        let tz = TimeZone(identifier: row.timezone ?? "") ?? TimeZone.current
        timezoneCache[habitId] = tz
        return tz
    }

    private func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        let res = try await client.from("habit_occurrences").select("id")
            .eq("habit_id", value: habitId.uuidString).eq("day_key", value: DayKeyUtils.sanitize(dayKey)).limit(1).execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }

    private func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID {
        let normalizedKey = DayKeyUtils.sanitize(dayKey)
        if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
        struct InsertOcc: Encodable { let habit_id: String; let day_key: String }
        let payload = InsertOcc(habit_id: habitId.uuidString, day_key: normalizedKey)
        do {
            let res = try await client.from("habit_occurrences").upsert(payload, onConflict: "habit_id,day_key").select("id").single().execute()
            struct Row: Decodable { let id: UUID }
            return try JSONDecoder.tv().decode(Row.self, from: res.data).id
        } catch {
            if let id = try await fetchOccurrenceId(habitId: habitId, dayKey: normalizedKey) { return id }
            throw error
        }
    }

    private func fetchProgressId(occurrenceId: UUID) async throws -> UUID? {
        let res = try await client.from("habit_progress").select("id").eq("occurrence_id", value: occurrenceId.uuidString).limit(1).execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }

    private func fetchTrackGoalTotal(habitId: UUID) async throws -> Int? {
        let res = try await client.from("habit_track_goal").select("goal_value").eq("habit_id", value: habitId.uuidString).limit(1).execute()
        struct Row: Decodable { let goal_value: Int }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.goal_value
    }
    
    // MARK: - Schedule End Time Calculation
    
    /// Fetches the habit's schedule and calculates the end_at time for the given date.
    /// For late starts (after scheduled end time), returns actual_start + planned_duration
    /// to support make-up sessions. Returns nil if the habit doesn't have a schedule.
    private func calculateScheduledEndTime(habitId: UUID, date: Date, timezone: TimeZone) async -> String? {
        // Fetch habit type and schedule
        struct HabitRow: Decodable {
            let habit_type: String?
        }
        
        guard let habitType = try? await client
            .from("habits")
            .select("habit_type")
            .eq("id", value: habitId.uuidString)
            .single()
            .execute(),
              let row = try? JSONDecoder.tv().decode(HabitRow.self, from: habitType.data),
              row.habit_type == "schedule" else {
            return nil
        }
        
        // Fetch schedule times
        struct ScheduleRow: Decodable { let from_time: String; let to_time: String }
        guard let schedRes = try? await client
            .from("habit_schedule")
            .select("from_time,to_time")
            .eq("habit_id", value: habitId.uuidString)
            .limit(1)
            .execute(),
              let schedule = try? JSONDecoder.tv().decode([ScheduleRow].self, from: schedRes.data).first else {
            return nil
        }
        
        // Calculate scheduled times
        guard let fromSeconds = HabitDateFormatter.secondsSinceMidnight(schedule.from_time),
              let toSeconds = HabitDateFormatter.secondsSinceMidnight(schedule.to_time) else {
            return nil
        }
        
        // Get midnight of the given date in the habit's timezone
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timezone
        let dayStart = calendar.startOfDay(for: date)
        
        // Calculate scheduled start and end times
        let scheduledStartDate = dayStart.addingTimeInterval(TimeInterval(fromSeconds))
        var scheduledEndDate = dayStart.addingTimeInterval(TimeInterval(toSeconds))
        
        // Handle overnight schedules (e.g., 22:00 - 06:00)
        if toSeconds <= fromSeconds {
            scheduledEndDate = scheduledEndDate.addingTimeInterval(86400) // Add 24 hours
        }
        
        // Calculate planned duration
        let plannedDuration = scheduledEndDate.timeIntervalSince(scheduledStartDate)
        
        let now = Date()
        
        // If starting after the scheduled window, use actual start + planned duration
        // This supports make-up sessions for undone/reset habits
        if now > scheduledEndDate {
            let lateEndDate = now.addingTimeInterval(plannedDuration)
            HabitLogger.debug("Late start detected: using planned duration \(plannedDuration)s, end=\(lateEndDate)")
            return HabitDateFormatter.iso8601.string(from: lateEndDate)
        }
        
        // Normal case: use scheduled end time
        return HabitDateFormatter.iso8601.string(from: scheduledEndDate)
    }
    
    /// Updates the end_at field for an existing occurrence.
    private func updateOccurrenceEndAt(habitId: UUID, dayKey: String, endAt: String) async throws {
        guard let occId = try await fetchOccurrenceId(habitId: habitId, dayKey: dayKey) else { return }
        _ = try await client.from("habit_occurrences")
            .update(["end_at": endAt])
            .eq("id", value: occId.uuidString)
            .execute()
    }
}

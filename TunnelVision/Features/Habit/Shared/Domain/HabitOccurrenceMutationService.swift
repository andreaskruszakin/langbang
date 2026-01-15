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

struct HabitOccurrenceMutationService: HabitOccurrenceMutationServiceType, OccurrenceServiceType {
    private let habitRepository: HabitRepositoryProtocol
    private let edgeRepository: EdgeRepositoryProtocol

    init(
        habitRepository: HabitRepositoryProtocol,
        edgeRepository: EdgeRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.edgeRepository = edgeRepository
    }

    // MARK: - Start

    func start(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        guard await AuthStore.shared.currentUser?.id != nil else { throw ServiceError.notAuthenticated }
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
        guard await AuthStore.shared.currentUser?.id != nil else { throw ServiceError.notAuthenticated }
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
        do {
            let params = UpsertProgParams(p_habit_id: habitId.supabaseString, p_day_key: dayKey, p_value: 100, p_unit: "percent", p_completed: true)
            try await self.habitRepository.upsertHabitProgressParams(params: params)
        } catch {
            try await completeFallback(habitId: habitId, dayKey: dayKey)
        }
        return HabitCompletion(id: UUID(), habitId: habitId, dateKey: dayKey, completedAt: Date())
    }

    // MARK: - Uncomplete

    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        guard await AuthStore.shared.currentUser?.id != nil else { throw ServiceError.notAuthenticated }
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
//                let payload = HabitProgressUpdatePayload(value: 0, unit: "percent", completed: false, is_skipped: false, completed_at: nil)
                try await self.habitRepository.updateHabitProgressExtended(id: progId, value: 0, unit: "percent", completed: false, isSkipped: false, completedAt: nil)
            }
        }
        
        // ALWAYS clear both start_at and end_at to fully reset the occurrence
        // This is needed for schedule/timer habits to properly reset their state
        try await self.habitRepository.clearHabitOccurrence(id: occUUID)
        HabitLogger.debug("uncomplete: cleared for \(occUUID)")
    }

    // MARK: - Skip
    
    func skip(habitId: UUID, date: Date) async throws {
        guard await AuthStore.shared.currentUser?.id != nil else { throw ServiceError.notAuthenticated }
        let tz = try await habitTimezone(for: habitId)
        let dayKey = DayKeyUtils.dayKey(date, timeZone: tz)
        
        HabitLogger.debug("skip: habitId=\(habitId), dayKey=\(dayKey)")
        
        // Ensure occurrence exists
        let occId = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        
        // Update or insert progress with is_skipped = true, completed = false
        // Note: This requires the is_skipped column in habit_progress table
        if let progId = try await fetchProgressId(occurrenceId: occId) {
            let payload = UpdateSkipProg(completed: false, is_skipped: true, completed_at: nil)
            try await self.habitRepository.updateSkipHabitProgress(id: progId, payload: payload)
        } else {
            let payload = InsertSkipProg(
                occurrence_id: occId.uuidString,
                value: 0,
                unit: "percent",
                completed: false,
                is_skipped: true
            )
            try await self.habitRepository.insertSkipHabitProgress(payload: payload)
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
            let params = UpsertProgParams(p_habit_id: habitId.supabaseString, p_day_key: dayKey, p_value: Double(done), p_unit: "reps", p_completed: isComplete)
            try await self.habitRepository.upsertHabitProgressParams(params: params)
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
        
        try await self.habitRepository.clearSkippedFlag(id: progId)
        HabitLogger.debug("setTrackProgress: cleared is_skipped flag for habit \(habitId)")
    }

    // MARK: - CAS RPC calls

    private func callStartCAS(habitId: UUID, dayKey: String, startAt: String, ifMatch: Date) async throws -> String {
        try await self.edgeRepository.callStartCAS(habitId: habitId, dayKey: dayKey, startAt: startAt, ifMatch: ifMatch)
    }

    private func callProgressCAS(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, ifMatch: Date) async throws -> String {
        try await self.edgeRepository.callProgressCAS(habitId: habitId, dayKey: dayKey, value: value, unit: unit, completed: completed, ifMatch: ifMatch)
    }

    private func callUncompleteCAS(habitId: UUID, dayKey: String, ifMatch: Date) async throws -> String {
        try await self.edgeRepository.callUncompleteCAS(habitId: habitId, dayKey: dayKey, ifMatch: ifMatch)
    }



    // MARK: - Fallback helpers

    private func startFallback(habitId: UUID, dayKey: String, startAt: String, endAt: String?) async throws {
        let occId = try await fetchOccurrenceId(habitId: habitId, dayKey: dayKey)
        if let id = occId {
            // Update with both start_at and end_at if available
            if let endAt = endAt {
                let payload = UpdateOcc(start_at: startAt, end_at: endAt)
                try await self.habitRepository.updateHabitOccurrence(id: id, payload: payload)
            } else {
                try await self.habitRepository.updateHabitOccurrence(id: id, startAt: startAt)
            }
            
            // CRITICAL: Also reset progress to clear any stale completed state
            // This ensures starting after undo doesn't see completed=true from previous session
            if let progId = try await fetchProgressId(occurrenceId: id) {
                let payload = ResetProgress(completed: false, is_skipped: false, completed_at: .null)
                try await self.habitRepository.resetHabitProgress(id: progId, payload: payload)
                HabitLogger.debug("start: reset progress completed=false for occurrence \(id)")
            }
        } else {
            let payload = InsertOcc(habit_id: habitId.uuidString, day_key: dayKey, start_at: startAt, end_at: endAt)
            try await self.habitRepository.insertHabitOccurrence(payload: payload)
        }
    }

    private func completeFallback(habitId: UUID, dayKey: String) async throws {
        let occUUID = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        if let existing = try await fetchProgressId(occurrenceId: occUUID) {
            let payload = UpdateCompleteProg(value: 100, unit: "percent", completed: true, completed_at: HabitDateFormatter.iso8601.string(from: Date()))
            try await self.habitRepository.updateCompleteHabitProgress(id: existing, payload: payload)
        } else {
            let payload = InsertCompleteProg(occurrence_id: occUUID.uuidString, value: 100, unit: "percent", completed: true, completed_at: HabitDateFormatter.iso8601.string(from: Date()))
            try await self.habitRepository.insertCompleteHabitProgress(payload: payload)
        }
    }

    private func setTrackProgressFallback(habitId: UUID, dayKey: String, done: Int, isComplete: Bool) async throws {
        let occId = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        if let progId = try await fetchProgressId(occurrenceId: occId) {
            // IMPORTANT: Also clear is_skipped when setting progress (handles undo of skipped habits)
            let completedAt = isComplete ? HabitDateFormatter.iso8601.string(from: Date()) : nil
            let payload = UpdateTrackProg(value: Double(done), unit: "reps", completed: isComplete, is_skipped: false, completed_at: completedAt)
            try await self.habitRepository.updateTrackHabitProgress(id: progId, payload: payload)
        } else {
            let completedAt = isComplete ? HabitDateFormatter.iso8601.string(from: Date()) : nil
            let payload = InsertTrackProg(occurrence_id: occId.uuidString, value: Double(done), unit: "reps", completed: isComplete, is_skipped: false, completed_at: completedAt)
            try await self.habitRepository.insertTrackHabitProgress(payload: payload)
        }
    }

    // MARK: - Private helpers

    private func habitTimezone(for habitId: UUID) async throws -> TimeZone {
        let timezoneString = try await self.habitRepository.fetchHabitTimezone(id: habitId)
        return TimeZone(identifier: timezoneString ?? "") ?? TimeZone.current
    }

    private func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        try await self.habitRepository.fetchOccurrenceId(habitId: habitId, dayKey: dayKey)
    }

    private func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID {
        let normalizedKey = DayKeyUtils.sanitize(dayKey)
        return try await self.habitRepository.upsertHabitOccurrenceLite(habitId: habitId, dayKey: normalizedKey)
    }

    private func fetchProgressId(occurrenceId: UUID) async throws -> UUID? {
        try await self.habitRepository.fetchProgressId(occurrenceId: occurrenceId)
    }

    private func fetchTrackGoalTotal(habitId: UUID) async throws -> Int? {
        try await self.habitRepository.fetchTrackGoalValue(habitId: habitId)
    }
    
    // MARK: - Schedule End Time Calculation
    
    /// Fetches the habit's schedule and calculates the end_at time for the given date.
    /// For late starts (after scheduled end time), returns actual_start + planned_duration
    /// to support make-up sessions. Returns nil if the habit doesn't have a schedule.
    private func calculateScheduledEndTime(habitId: UUID, date: Date, timezone: TimeZone) async -> String? {
        // Fetch habit type and schedule
        guard let habitType = try? await self.habitRepository.fetchHabitType(id: habitId),
              habitType == "schedule" else {
            return nil
        }
        
        // Fetch schedule times
        guard let schedule = try? await self.habitRepository.fetchHabitSchedule(habitId: habitId) else {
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
        guard let occId = try await self.habitRepository.fetchOccurrenceId(habitId: habitId, dayKey: dayKey) else { return }
        try await self.habitRepository.updateOccurrenceEndAt(id: occId, endAt: endAt)
    }
}

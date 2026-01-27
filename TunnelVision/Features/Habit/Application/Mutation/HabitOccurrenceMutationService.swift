import Foundation

// MARK: - Protocol

public protocol HabitOccurrenceMutationServiceType: Sendable {
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func skip(habitId: UUID, date: Date) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
}

// MARK: - Implementation

public struct HabitOccurrenceMutationService: HabitOccurrenceMutationServiceType, OccurrenceServiceType, @unchecked Sendable {
    private let habitRepository: HabitRepositoryProtocol
    private let edgeRepository: EdgeRepositoryProtocol
    private let habitSummaryRepository: HabitSummaryRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    public init(
        habitRepository: HabitRepositoryProtocol,
        edgeRepository: EdgeRepositoryProtocol,
        habitSummaryRepository: HabitSummaryRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitRepository = habitRepository
        self.edgeRepository = edgeRepository
        self.habitSummaryRepository = habitSummaryRepository
        self.sessionProvider = sessionProvider
    }

    // MARK: - Start

    public func start(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else { throw ServiceError.notAuthenticated }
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

    public func complete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws -> HabitCompletion {
        guard sessionProvider.getCurrentSession()?.userId != nil else { throw ServiceError.notAuthenticated }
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
                return HabitCompletion(dayKey: dayKey)
            } catch ServiceError.conflict {
                throw ServiceError.conflict
            } catch {
                HabitLogger.warn("complete CAS failed, falling back to legacy: \(error.localizedDescription)")
                // Fall through to legacy path
            }
        }

        // Standard path
        try await completeFallback(habitId: habitId, dayKey: dayKey)
        return HabitCompletion(dayKey: dayKey)
    }

    // MARK: - Uncomplete

    public func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else { throw ServiceError.notAuthenticated }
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
                let progress = try await self.habitRepository.fetchHabitProgress(id: progId)
                let updatedProgress = HabitOccurrence.ProgressData(
                    id: progress.id,
                    value: 0,
                    unit: .percent,
                    completed: false,
                    completedAt: nil,
                    isSkipped: false,
                    updatedAt: Date()
                )
                _ = try await self.habitRepository.updateHabitProgress(updatedProgress)
            }
        }
        
        // ALWAYS clear both start_at and end_at to fully reset the occurrence
        // This is needed for schedule/timer habits to properly reset their state
        let occurrence = try await self.habitRepository.fetchHabitOccurrence(id: occUUID)
        let updatedOccurrence = HabitOccurrence(
            id: occurrence.id,
            habitId: occurrence.habitId,
            dayKey: occurrence.dayKey,
            startAt: nil,
            endAt: nil,
            updatedAt: Date(),
            progress: occurrence.progress
        )
        _ = try await self.habitRepository.updateHabitOccurrence(updatedOccurrence)
        HabitLogger.debug("uncomplete: cleared for \(occUUID)")
    }

    // MARK: - Skip
    
    public func skip(habitId: UUID, date: Date) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else { throw ServiceError.notAuthenticated }
        let tz = try await habitTimezone(for: habitId)
        let dayKey = DayKeyUtils.dayKey(date, timeZone: tz)
        
        HabitLogger.debug("skip: habitId=\(habitId), dayKey=\(dayKey)")
        
        // Ensure occurrence exists
        let occId = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        let now = Date()
        
        // Update or insert progress with is_skipped = true, completed = false
        if let progId = try await fetchProgressId(occurrenceId: occId) {
            let progress = try await self.habitRepository.fetchHabitProgress(id: progId)
            let updatedProgress = HabitOccurrence.ProgressData(
                id: progress.id,
                value: progress.value,
                unit: progress.unit,
                completed: false,
                completedAt: nil,
                isSkipped: true,
                updatedAt: now
            )
            _ = try await self.habitRepository.updateHabitProgress(updatedProgress)
        } else {
            let newProgress = HabitOccurrence.ProgressData(
                id: UUID(),
                value: 0,
                unit: .percent,
                completed: false,
                completedAt: nil,
                isSkipped: true,
                updatedAt: now
            )
            _ = try await self.habitRepository.createHabitProgress(newProgress, occurrenceId: occId)
        }
        
        HabitLogger.debug("skip: marked habit \(habitId) as skipped for \(dayKey)")
    }

    // MARK: - Set Track Progress

    public func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date? = nil) async throws {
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

        // Standard path - always clears is_skipped when setting progress
        try await setTrackProgressFallback(habitId: habitId, dayKey: dayKey, done: done, isComplete: isComplete)
        // Ensure is_skipped is cleared
        try await clearSkippedFlag(habitId: habitId, dayKey: dayKey)
    }
    
    /// Clears the is_skipped flag for an occurrence's progress
    private func clearSkippedFlag(habitId: UUID, dayKey: String) async throws {
        guard let occId = try await fetchOccurrenceId(habitId: habitId, dayKey: dayKey),
              let progId = try await fetchProgressId(occurrenceId: occId) else { return }
        
        let progress = try await self.habitRepository.fetchHabitProgress(id: progId)
        let updatedProgress = HabitOccurrence.ProgressData(
            id: progress.id,
            value: progress.value,
            unit: progress.unit,
            completed: progress.completed,
            completedAt: progress.completedAt,
            isSkipped: false,
            updatedAt: Date()
        )
        _ = try await self.habitRepository.updateHabitProgress(updatedProgress)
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
        let now = Date()
        
        if let id = occId {
            let occurrence = try await self.habitRepository.fetchHabitOccurrence(id: id)
            let updatedOccurrence = HabitOccurrence(
                id: occurrence.id,
                habitId: occurrence.habitId,
                dayKey: occurrence.dayKey,
                startAt: startAt.iso8601ToDate(),
                endAt: endAt?.iso8601ToDate(),
                updatedAt: now,
                progress: occurrence.progress
            )
            _ = try await self.habitRepository.updateHabitOccurrence(updatedOccurrence)
            
            // CRITICAL: Also reset progress to clear any stale completed state
            if let progId = try await fetchProgressId(occurrenceId: id) {
                let progress = try await self.habitRepository.fetchHabitProgress(id: progId)
                let updatedProgress = HabitOccurrence.ProgressData(
                    id: progress.id,
                    value: progress.value,
                    unit: progress.unit,
                    completed: false,
                    completedAt: nil,
                    isSkipped: false,
                    updatedAt: now
                )
                _ = try await self.habitRepository.updateHabitProgress(updatedProgress)
                HabitLogger.debug("start: reset progress completed=false for occurrence \(id)")
            }
        } else {
            let newOccurrence = HabitOccurrence(
                id: UUID(),
                habitId: habitId,
                dayKey: dayKey,
                startAt: startAt.iso8601ToDate(),
                endAt: endAt?.iso8601ToDate(),
                updatedAt: now,
                progress: nil
            )
            _ = try await self.habitRepository.createHabitOccurrence(newOccurrence)
        }
    }

    private func completeFallback(habitId: UUID, dayKey: String) async throws {
        let occUUID = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        let now = Date()
        
        if let progId = try await fetchProgressId(occurrenceId: occUUID) {
            let progress = try await self.habitRepository.fetchHabitProgress(id: progId)
            let updatedProgress = HabitOccurrence.ProgressData(
                id: progress.id,
                value: 100,
                unit: .percent,
                completed: true,
                completedAt: now,
                isSkipped: progress.isSkipped,
                updatedAt: now
            )
            _ = try await self.habitRepository.updateHabitProgress(updatedProgress)
        } else {
            let newProgress = HabitOccurrence.ProgressData(
                id: UUID(),
                value: 100,
                unit: .percent,
                completed: true,
                completedAt: now,
                isSkipped: false,
                updatedAt: now
            )
            _ = try await self.habitRepository.createHabitProgress(newProgress, occurrenceId: occUUID)
        }
    }

    private func setTrackProgressFallback(habitId: UUID, dayKey: String, done: Int, isComplete: Bool) async throws {
        let occId = try await ensureOccurrence(habitId: habitId, dayKey: dayKey)
        let completedAt = isComplete ? Date() : nil

        if let progId = try await fetchProgressId(occurrenceId: occId) {
            let progress = try await self.habitRepository.fetchHabitProgress(id: progId)
            let updatedProgress = HabitOccurrence.ProgressData(
                id: progress.id,
                value: Double(done),
                unit: .reps,
                completed: isComplete,
                completedAt: completedAt,
                isSkipped: false,
                updatedAt: Date()
            )
            _ = try await self.habitRepository.updateHabitProgress(updatedProgress)
        } else {
            let newProgress = HabitOccurrence.ProgressData(
                id: UUID(),
                value: Double(done),
                unit: .reps,
                completed: isComplete,
                completedAt: completedAt,
                isSkipped: false,
                updatedAt: Date()
            )
            _ = try await self.habitRepository.createHabitProgress(newProgress, occurrenceId: occId)
        }
    }

    // MARK: - Private helpers

    private func habitTimezone(for habitId: UUID) async throws -> TimeZone {
        let summary = try await self.habitSummaryRepository.fetchHabitSummary(id: habitId)
        return TimeZone(identifier: summary.timezone) ?? TimeZone.current
    }

    private func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        try await self.habitRepository.fetchHabitOccurrenceId(habitId: habitId, dayKey: dayKey)
    }

    private func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID {
        let occ = try await self.habitRepository.createHabitOccurrence(habitId: habitId, dayKey: dayKey)
        return occ.id
    }

    private func fetchProgressId(occurrenceId: UUID) async throws -> UUID? {
        let occurrence = try await self.habitRepository.fetchHabitOccurrence(id: occurrenceId)
        return occurrence.progress?.id
    }

    private func fetchTrackGoalTotal(habitId: UUID) async throws -> Int? {
        let summary = try await self.habitSummaryRepository.fetchHabitSummary(id: habitId)
        return summary.trackGoalValue
    }
    
    // MARK: - Schedule End Time Calculation
    
    /// Fetches the habit's schedule and calculates the end_at time for the given date.
    /// For late starts (after scheduled end time), returns actual_start + planned_duration
    /// to support make-up sessions. Returns nil if the habit doesn't have a schedule.
    private func calculateScheduledEndTime(habitId: UUID, date: Date, timezone: TimeZone) async -> String? {
        // Fetch habit
        guard let habit = try? await self.habitRepository.fetchHabit(id: habitId),
              habit.habitType == .schedule,
              let schedule = habit.schedule else {
            return nil
        }
        
        // Calculate scheduled times
        let fromTimeStr = schedule.fromTime.asString
        let toTimeStr = schedule.toTime.asString

        guard let fromSeconds = HabitDateFormatter.secondsSinceMidnight(fromTimeStr),
              let toSeconds = HabitDateFormatter.secondsSinceMidnight(toTimeStr) else {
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
        guard let occId = try await self.habitRepository.fetchHabitOccurrenceId(habitId: habitId, dayKey: dayKey) else { return }
        let occurrence = try await self.habitRepository.fetchHabitOccurrence(id: occId)
        
        // Create new occurrence with updated endAt
        let updatedOccurrence = HabitOccurrence(
            id: occurrence.id,
            habitId: occurrence.habitId,
            dayKey: occurrence.dayKey,
            startAt: occurrence.startAt,
            endAt: endAt.iso8601ToDate(),
            updatedAt: occurrence.updatedAt,
            progress: occurrence.progress
        )
        
        _ = try await self.habitRepository.updateHabitOccurrence(updatedOccurrence)
    }
    
    // MARK: - Private Helpers
    
    private func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        try await self.habitRepository.fetchHabitOccurrenceId(habitId: habitId, dayKey: dayKey)
    }
}

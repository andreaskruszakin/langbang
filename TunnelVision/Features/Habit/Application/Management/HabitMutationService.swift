import Foundation

/// Mutates habit records and related child rows (schedule/timer/track/recurrence/reminders).
public final class HabitMutationService: Sendable {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let defaultVisionProvider: DefaultVisionProviding
    private let draftCache: HabitDraftCache
    private let shieldRepository: ShieldRepository
    private let calendar = Date.tv_calendar
    private let outbox: HabitOutboxQueue?
    private let queueOnNetworkError: Bool
    private let localRepository: LocalHabitRepository

    init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        defaultVisionProvider: DefaultVisionProviding,
        draftCache: HabitDraftCache,
        shieldRepository: ShieldRepository,
        outbox: HabitOutboxQueue? = nil,
        queueOnNetworkError: Bool = true,
        localRepository: LocalHabitRepository = LocalHabitRepository()
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.defaultVisionProvider = defaultVisionProvider
        self.draftCache = draftCache
        self.shieldRepository = shieldRepository
        self.outbox = outbox
        self.queueOnNetworkError = queueOnNetworkError
        self.localRepository = localRepository
    }

    // MARK: - Insert
    func createHabit(from draft: HabitDraft, withId forcedId: UUID? = nil) async throws -> Habit {
        let createdId = forcedId ?? UUID()
        do {
            return try await createHabitOnline(from: draft, habitId: createdId)
        } catch {
            if queueOnNetworkError, isNetworkError(error),
               let outbox,
               let userId = sessionProvider.getCurrentSession()?.userId {
                let snapshot = HabitDraftSnapshot(draft: draft)
                let local = makeLocalHabit(from: draft, userId: userId, habitId: createdId, existing: nil)
                await localRepository.upsertHabit(local)
                await MainActor.run {
                    outbox.enqueue(.init(habitId: createdId, type: .create, draft: snapshot))
                }
                return local
            }
            throw error
        }
    }

    // MARK: - Update
    /// Updates an existing habit row by id with fields from the draft.
    func updateHabit(id: UUID, from draft: HabitDraft) async throws -> Habit {
        do {
            return try await updateHabitOnline(id: id, from: draft)
        } catch {
            if queueOnNetworkError, isNetworkError(error),
               let outbox,
               let userId = sessionProvider.getCurrentSession()?.userId {
                let snapshot = HabitDraftSnapshot(draft: draft)
                let existing = await localRepository.fetchHabit(id: id)
                let local = makeLocalHabit(from: draft, userId: userId, habitId: id, existing: existing)
                await localRepository.upsertHabit(local)
                await MainActor.run {
                    outbox.enqueue(.init(habitId: id, type: .update, draft: snapshot))
                }
                return local
            }
            throw error
        }
    }

    // MARK: - Delete
    /// Deletes a habit and all its related data (schedule, timer, track goal, recurrence, occurrences, progress).
    /// Relies on FK cascade for occurrences → progress; removes other children explicitly.
    func deleteHabit(id: UUID) async throws {
        do {
            try await deleteHabitOnline(id: id)
        } catch {
            if queueOnNetworkError, isNetworkError(error),
               let outbox {
                await localRepository.softDeleteHabit(id: id)
                await MainActor.run {
                    outbox.enqueue(.init(habitId: id, type: .delete))
                }
                return
            }
            throw error
        }
    }

    // MARK: - Helpers

    private func createHabitOnline(from draft: HabitDraft, habitId: UUID) async throws -> Habit {
        try await withDBCallCount(label: "HabitMutationService.createHabit") {
            guard let userId = sessionProvider.getCurrentSession()?.userId else {
                throw ServiceError.notAuthenticated
            }

            // Resolve vision in parallel with nothing (this is the first network call)
            let sanitizedDraft = try await resolvedDraftWithVision(from: draft, userId: userId)

            // Insert the base habit row - this must complete first as other tables depend on habit_id
            var payload = HabitInsertPayload(userId: userId, draft: sanitizedDraft)
            if requiresAuxiliaryRow(for: sanitizedDraft.type) {
                payload.habit_type = nil
            }

            let habitPayload: [String: AnyCodable] = [
                "id": AnyCodable(habitId.uuidString),
                "user_id": AnyCodable(payload.user_id),
                "title": AnyCodable(payload.title as Any),
                "emoji": AnyCodable(payload.emoji as Any),
                "frequency_type": AnyCodable(payload.frequency_type as Any),
                "habit_type": AnyCodable(payload.habit_type as Any),
                "timezone": AnyCodable(payload.timezone as Any),
                "vision_group_id": AnyCodable(payload.vision_group_id as Any)
            ]

            _ = try await habitRepository.insertHabit(payload: habitPayload)

            // Run auxiliary operations in parallel for speed
            // These are independent and can execute concurrently
            try await withThrowingTaskGroup(of: Void.self) { group in
                // 1. Auxiliary rows (schedule/timer/track goal + persist type)
                group.addTask {
                    try await self.upsertAuxiliaryRows(for: habitId, with: sanitizedDraft, createdType: sanitizedDraft.type)
                }

                // 2. Recurrence (frequency + days)
                group.addTask {
                    try await self.upsertRecurrence(for: habitId, selectedDays: sanitizedDraft.selectedDays)
                }

                // 3. Reminder
                group.addTask {
                    try await self.upsertReminder(for: habitId, with: sanitizedDraft)
                }

                // Wait for all tasks to complete
                try await group.waitForAll()
            }

            // Ensure occurrences exist for the current week so the new habit appears immediately.
            await ensureOccurrencesForCurrentWeek()

            return try await habitRepository.fetchHabit(id: habitId)
        }
    }

    private func updateHabitOnline(id: UUID, from draft: HabitDraft) async throws -> Habit {
        try await withDBCallCount(label: "HabitMutationService.updateHabit") {
            guard let userId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }

            let sanitizedDraft = try await resolvedDraftWithVision(from: draft, userId: userId)
            let newType = sanitizedDraft.type

            // Fetch the current habit type to detect type changes
            let oldType = try await fetchCurrentHabitType(id: id)
            let typeIsChanging = oldType != nil && oldType != newType

            // If type is changing, we need a specific order to satisfy DB constraints:
            // 1. Clear habit_type to NULL (so habit doesn't require old child row)
            // 2. Delete old auxiliary row
            // 3. Create new auxiliary row
            // 4. Set habit_type to new value (persistHabitType does this)
            if typeIsChanging, let old = oldType {
                // Step 1: Clear habit_type to NULL
                try await clearHabitType(id: id)
                // Step 2: Delete old auxiliary row
                switch old {
                case .timer: try await habitRepository.deleteHabitTimer(habitId: id)
                case .schedule: try await habitRepository.deleteHabitSchedule(habitId: id)
                case .track: try await habitRepository.deleteHabitTrackGoal(habitId: id)
                }
            }

            // Update the habit row (without changing habit_type - that's done by persistHabitType later)
            let payload = HabitUpdatePayload(draft: sanitizedDraft, clearHabitType: true)

            let habitPayload: [String: AnyCodable] = [
                "title": AnyCodable(payload.title as Any),
                "emoji": AnyCodable(payload.emoji as Any),
                "frequency_type": AnyCodable(payload.frequency_type as Any),
                "habit_type": AnyCodable(payload.habit_type as Any),
                "timezone": AnyCodable(payload.timezone as Any),
                "vision_group_id": AnyCodable(payload.vision_group_id as Any)
            ]

            try await habitRepository.updateHabit(id: id, payload: habitPayload)

            // Run auxiliary operations in parallel
            // Note: upsertAuxiliaryRows will create the child row THEN call persistHabitType
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask {
                    try await self.upsertAuxiliaryRows(for: id, with: sanitizedDraft, createdType: newType)
                }
                group.addTask {
                    try await self.upsertRecurrence(for: id, selectedDays: sanitizedDraft.selectedDays)
                }
                group.addTask {
                    try await self.upsertReminder(for: id, with: sanitizedDraft)
                }
                try await group.waitForAll()
            }

            // Invalidate cache after update
            await draftCache.invalidate(id: id)

            return try await habitRepository.fetchHabit(id: id)
        }
    }

    private func deleteHabitOnline(id: UUID) async throws {
        try await withDBCallCount(label: "HabitMutationService.deleteHabit") {
            guard sessionProvider.getCurrentSession()?.userId != nil else { throw ServiceError.notAuthenticated }
            try await habitRepository.deleteHabit(id: id)
            await draftCache.invalidate(id: id)
            shieldRepository.clearAllResets(for: id)
            #if DEBUG
            print("✅ [HabitMutationService] Deleted habit \(id) and all related data")
            #endif
        }
    }

    /// Ensures occurrences exist for the current week window (Mon → Sun).
    /// This prevents newly created habits from missing the feed until a refresh.
    func ensureOccurrencesForCurrentWeek() async {
        let start = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())) ?? Date().tv_midnightUTC()
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
        do {
            _ = try await habitRepository.ensureOccurrences(startDate: start, endDate: end)
        } catch {
            #if DEBUG
            print("⚠️ [HabitMutationService] ensureOccurrencesForCurrentWeek failed: \(error.localizedDescription)")
            #endif
        }
    }

    /// Fetches the current habit type from the database
    private func fetchCurrentHabitType(id: UUID) async throws -> HabitType? {
        let habit = try await habitRepository.fetchHabit(id: id)
        return habit.habitType
    }

    /// Clears the habit_type to NULL (used during type changes)
    private func clearHabitType(id: UUID) async throws {
        try await habitRepository.updateHabit(id: id, payload: ["habit_type": AnyCodable(NSNull())])
    }

    private func makeLocalHabit(from draft: HabitDraft, userId: UUID, habitId: UUID, existing: Habit?) -> Habit {
        let emoji = draft.emoji ?? HabitDraft.defaultEmoji
        let timezone = draft.timezone ?? TimeZone.current.identifier
        let createdAt = existing?.createdAt ?? Date()
        let updatedAt = Date()

        let schedule: Habit.ScheduleData? = {
            guard let from = draft.fromTime, let to = draft.toTime,
                  let fromHour = from.hour, let fromMinute = from.minute,
                  let toHour = to.hour, let toMinute = to.minute else { return nil }
            let fromTime = Habit.TimeOfDay(hour: fromHour, minute: fromMinute)
            let toTime = Habit.TimeOfDay(hour: toHour, minute: toMinute)
            return Habit.ScheduleData(fromTime: fromTime, toTime: toTime)
        }()

        let timer: Habit.TimerData? = draft.durationSeconds.map { Habit.TimerData(durationSeconds: $0) }

        let trackGoal: Habit.TrackGoalData? = {
            guard draft.goalEnabled,
                  let value = draft.goalValue,
                  let unit = draft.goalUnit else { return nil }
            return Habit.TrackGoalData(goalValue: value, goalUnit: unit)
        }()

        let frequency = frequencyType(from: draft.selectedDays)
        let recurrence = Habit.RecurrenceData(frequency: frequency, days: draft.selectedDays)

        let reminders: [Habit.ReminderData] = {
            guard draft.reminderOn else { return [] }
            let time = draft.reminderAt ?? draft.fromTime ?? DateComponents(hour: 9, minute: 0)
            guard let hour = time.hour, let minute = time.minute else { return [] }
            let timeOfDay = Habit.TimeOfDay(hour: hour, minute: minute)
            return [Habit.ReminderData(id: UUID(), atTime: timeOfDay, enabled: true)]
        }()

        return Habit(
            id: habitId,
            userId: userId,
            title: draft.name,
            emoji: emoji,
            habitType: draft.type,
            timezone: timezone,
            visibility: existing?.visibility ?? .private,
            visionGroupId: draft.visionId,
            createdAt: createdAt,
            updatedAt: updatedAt,
            schedule: schedule,
            timer: timer,
            trackGoal: trackGoal,
            recurrence: recurrence,
            reminders: reminders
        )
    }

    private func frequencyType(from days: Set<Int>) -> FrequencyType {
        if days.isEmpty { return .none }
        if days.count == 7 { return .daily }
        let weekdays: Set<Int> = [1, 2, 3, 4, 5]
        let weekends: Set<Int> = [6, 7]
        if days == weekdays { return .weekdays }
        if days == weekends { return .weekends }
        if days.count == 1 { return .weekly }
        return .custom
    }

    private func isNetworkError(_ error: Error) -> Bool {
        let nsError = error as NSError
        let networkCodes = [
            NSURLErrorNotConnectedToInternet,
            NSURLErrorNetworkConnectionLost,
            NSURLErrorTimedOut,
            NSURLErrorCannotConnectToHost
        ]
        return networkCodes.contains(nsError.code) || nsError.domain == NSURLErrorDomain
    }

    // MARK: DTO (existing insert/update payloads)
    private struct HabitInsertPayload: Encodable {
        let user_id: String
        let title: String?
        let emoji: String?
        let frequency_type: String?
        var habit_type: String?
        let timezone: String?
        let visibility: String? = nil
        let vision_group_id: String?

        init(userId: UUID, draft: HabitDraft) {
            self.user_id = userId.uuidString
            self.title = draft.name
            self.emoji = draft.emoji
            self.frequency_type = Self.frequencyType(from: draft.selectedDays)
            self.habit_type = draft.type.rawValue
            self.timezone = draft.timezone
            self.vision_group_id = draft.visionId?.uuidString
        }

        static func frequencyType(from days: Set<Int>) -> String? {
            if days.isEmpty { return "none" }
            if days.count == 7 { return "daily" }
            let weekdays: Set<Int> = [1,2,3,4,5]
            let weekends: Set<Int> = [6,7]
            if days == weekdays { return "weekdays" }
            if days == weekends { return "weekends" }
            if days.count == 1 { return "weekly" }
            return "custom"
        }

        static func timeString(from comps: DateComponents?) -> String? {
            guard let hour = comps?.hour, let minute = comps?.minute else { return nil }
            let h = String(format: "%02d", hour)
            let m = String(format: "%02d", minute)
            return "\(h):\(m):00"
        }
    }

    private struct HabitUpdatePayload: Encodable {
        let title: String?
        let emoji: String?
        let frequency_type: String?
        let habit_type: String?
        let timezone: String?
        let vision_group_id: String?

        init(draft: HabitDraft, clearHabitType: Bool = false) {
            self.title = draft.name
            self.emoji = draft.emoji
            self.frequency_type = HabitInsertPayload.frequencyType(from: draft.selectedDays)
            self.habit_type = clearHabitType ? nil : draft.type.rawValue
            self.timezone = draft.timezone
            self.vision_group_id = draft.visionId?.uuidString
        }
    }

    /// Applies default emoji and ensures the draft is linked to a vision group.
    /// If no `visionId` is provided, this will resolve or create the per-user
    /// default "Better Me" group and attach its id (and label/emoji) to the draft.
    private func resolvedDraftWithVision(from draft: HabitDraft, userId: UUID) async throws -> HabitDraft {
        var result = draft.ensuringDefaultEmoji()

        guard result.visionId == nil else { return result }

        // Resolve or create the per-user default vision group via the injected service.
        let defaultVision = try await defaultVisionProvider.ensureDefaultVisionGroup()
        result.visionId = defaultVision.id

        if (result.visionTag?.isEmpty ?? true) {
            result.visionTag = defaultVision.name
        }
        if (result.visionEmoji?.isEmpty ?? true) {
            result.visionEmoji = defaultVision.emoji ?? VisionDefaults.emoji
        }

        return result
    }

    private func upsertAuxiliaryRows(for habitId: UUID, with draft: HabitDraft, createdType: HabitType) async throws {
        // Run type-specific upsert and type persistence in parallel
        try await withThrowingTaskGroup(of: Void.self) { group in
            switch createdType {
            case .schedule:
                let fromStr = HabitInsertPayload.timeString(from: draft.fromTime) ?? "00:00:00"
                let toStr = HabitInsertPayload.timeString(from: draft.toTime) ?? "00:00:00"
                group.addTask { try await self.upsertSchedule(habitId: habitId, from: fromStr, to: toStr) }
            case .timer:
                let seconds = draft.durationSeconds ?? 0
                group.addTask { try await self.upsertTimer(habitId: habitId, seconds: seconds) }
            case .track:
                group.addTask { try await self.upsertTrackGoal(habitId: habitId, draft: draft) }
            }

            // Wait for type-specific row to be created first
            try await group.waitForAll()
        }

        // Now persist the habit type (this depends on auxiliary row existing for some DB constraints)
        try await persistHabitType(createdType, habitId: habitId)

        // For track type, verify the goal exists (debug only, non-blocking)
        #if DEBUG
        if createdType == .track {
            Task { try? await self.ensureTrackGoalExists(habitId: habitId) }
        }
        #endif
    }

    private func upsertSchedule(habitId: UUID, from: String, to: String) async throws {
        guard !from.isEmpty, !to.isEmpty else {
            throw ServiceError.invalidPayload
        }
        guard let fromTime = Habit.TimeOfDay(from: from),
              let toTime = Habit.TimeOfDay(from: to) else {
            throw ServiceError.invalidPayload
        }
        let schedule = Habit.ScheduleData(fromTime: fromTime, toTime: toTime)

        // Check if schedule exists - create or update accordingly
        let existing = try await habitRepository.fetchHabitSchedule(habitId: habitId)
        if existing != nil {
            _ = try await habitRepository.updateHabitSchedule(schedule, habitId: habitId)
        } else {
            _ = try await habitRepository.createHabitSchedule(schedule, habitId: habitId)
        }
    }

    private func upsertTimer(habitId: UUID, seconds: Int) async throws {
        let timer = Habit.TimerData(durationSeconds: seconds)

        // Check if timer exists - create or update accordingly
        let existing = try await habitRepository.fetchHabitTimer(habitId: habitId)
        if existing != nil {
            _ = try await habitRepository.updateHabitTimer(timer, habitId: habitId)
        } else {
            _ = try await habitRepository.createHabitTimer(timer, habitId: habitId)
        }
    }

    private func upsertTrackGoal(habitId: UUID, draft: HabitDraft) async throws {
        let defaultUnit = HabitUnit.times.rawValue

        // When goal is disabled, use sensible defaults (1 time)
        // When goal is enabled, use the user's values
        let goalValue: Int
        let unit: String

        if draft.goalEnabled {
            goalValue = max(1, draft.goalValue ?? 1)
            unit = (draft.goalUnit?.isEmpty ?? true) ? defaultUnit : (draft.goalUnit ?? defaultUnit)
        } else {
            // Goal disabled - use default of 1 time
            goalValue = 1
            unit = defaultUnit
        }

        let trackGoal = Habit.TrackGoalData(goalValue: goalValue, goalUnit: unit)

        // Check if track goal exists - create or update accordingly
        let existing = try await habitRepository.fetchHabitTrackGoal(habitId: habitId)
        if existing != nil {
            _ = try await habitRepository.updateHabitTrackGoal(trackGoal, habitId: habitId)
        } else {
            _ = try await habitRepository.createHabitTrackGoal(trackGoal, habitId: habitId)
        }
    }

    private func persistHabitType(_ type: HabitType, habitId: UUID) async throws {
        try await habitRepository.updateHabit(id: habitId, payload: ["habit_type": AnyCodable(type.rawValue)])
        #if DEBUG
        let verify = try await habitRepository.fetchHabit(id: habitId)
        if verify.habitType != type {
            assertionFailure("Habit type persistence mismatch: expected \(type.rawValue) got \(verify.habitType.rawValue)")
        }
        #endif
    }

    private func ensureTrackGoalExists(habitId: UUID) async throws {
        _ = try await habitRepository.fetchHabitTrackGoal(habitId: habitId)
    }

    private func requiresAuxiliaryRow(for type: HabitType) -> Bool {
        switch type {
        case .schedule, .timer, .track:
            return true
        }
    }

    private func upsertRecurrence(for habitId: UUID, selectedDays: Set<Int>) async throws {
        let freqStr = HabitInsertPayload.frequencyType(from: selectedDays) ?? "daily"
        let frequency = FrequencyType(rawValue: freqStr) ?? .daily

        let recurrence = Habit.RecurrenceData(frequency: frequency, days: selectedDays)
        try await habitRepository.updateHabitRecurrence(recurrence, habitId: habitId)
    }

    /// Upserts or deletes the reminder for a habit based on the draft settings.
    private func upsertReminder(for habitId: UUID, with draft: HabitDraft) async throws {
        // If reminder is off, delete any existing reminder
        guard draft.reminderOn else {
            try await habitRepository.deleteHabitReminders(habitId: habitId)
            #if DEBUG
            print("🗑️ [HabitMutationService] Deleted reminder for habit \(habitId)")
            #endif
            return
        }

        // Get the time from reminderAt, fallback to fromTime (for schedule habits),
        // or use 9:00 AM as a default for Track/Timer habits that don't have a fromTime
        let time: DateComponents
        if let reminderAt = draft.reminderAt {
            time = reminderAt
        } else if let fromTime = draft.fromTime {
            time = fromTime
        } else {
            // Default to 9:00 AM for Track/Timer habits
            time = DateComponents(hour: 9, minute: 0)
        }

        guard let atTimeStr = HabitInsertPayload.timeString(from: time),
              let atTime = Habit.TimeOfDay(from: atTimeStr) else {
            #if DEBUG
            print("⚠️ [HabitMutationService] Failed to create time string for reminder")
            #endif
            return
        }

        // Standard approach: delete existing by habitId (cleanup) then create new
        try await habitRepository.deleteHabitReminders(habitId: habitId)

        let reminder = Habit.ReminderData(id: UUID(), atTime: atTime, enabled: true)
        _ = try await habitRepository.createHabitReminder(reminder, habitId: habitId)

        #if DEBUG
        print("📅 [HabitMutationService] Created reminder for habit \(habitId): at_time=\(atTime.asString)")
        #endif
    }

    private func withDBCallCount<T>(label: String, _ operation: () async throws -> T) async rethrows -> T {
        #if DEBUG
        let (result, count) = try await DBCallCounter.withCount(label: label, operation: operation)
        print("🧮 [DB] \(label) used \(count) calls")
        return result
        #else
        return try await operation()
        #endif
    }
}

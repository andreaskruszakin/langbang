import Foundation

/// Thin service responsible for creating and updating habit-like records
/// in the existing `public.habits` table. This keeps habit creation
/// logic out of views and allows unit testing in isolation.
final class HabitService {
    private let habitRepository: HabitRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let defaultVisionProvider: DefaultVisionProviding
    
    /// Simple in-memory cache for habit drafts (keyed by habit ID)
    private static let draftCache = HabitDraftCache()
    private static let cacheTTL: TimeInterval = 300 // 5 minutes
    
    static func invalidateCache(for id: UUID) async {
        await draftCache.invalidate(id: id)
    }

    init(
        habitRepository: HabitRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        defaultVisionProvider: DefaultVisionProviding
    ) {
        self.habitRepository = habitRepository
        self.visionRepository = visionRepository
        self.sessionProvider = sessionProvider
        self.defaultVisionProvider = defaultVisionProvider
    }

    // MARK: List
    public func fetchHabits(userId: UUID) async throws -> [Habit] {
        return try await self.habitRepository.fetchHabits(userId: userId)
    }

    // MARK: Read
    func readHabit(id: UUID) async throws -> Habit {
        return try await self.habitRepository.fetchHabit(id: id)
    }
    
    // MARK: - Load for Edit
    /// Loads all habit data needed for editing, including schedule/timer/track, recurrence, reminder, and vision.
    /// Returns a fully populated HabitDraft ready for the edit view.
    /// Uses caching for instant loading when data is fresh.
    func loadHabitForEdit(id: UUID) async throws -> HabitDraft {
        // Check cache first
        if let cached = await Self.draftCache.getValid(id: id, ttl: Self.cacheTTL) {
            #if DEBUG
            print("✅ [HabitService] Using cached draft for habit \(id)")
            #endif
            return cached
        }
        
        // Fetch all data at once using standard fetchHabit (which joins everything)
        let habit = try await self.habitRepository.fetchHabit(id: id)
        
        var draft = HabitDraft(
            existingHabitId: habit.id,
            name: habit.title,
            emoji: habit.emoji,
            type: habit.habitType,
            selectedDays: habit.recurrence.days,
            timezone: habit.timezone,
            visionId: habit.visionGroupId
        )
        
        // Parse schedule data
        if let schedule = habit.schedule {
            draft.fromTime = schedule.fromTime.toDateComponents()
            draft.toTime = schedule.toTime.toDateComponents()
        }
        
        // Parse timer data
        if let timer = habit.timer {
            draft.durationSeconds = timer.durationSeconds
        }
        
        // Parse track goal data
        if let track = habit.trackGoal {
            draft.goalValue = track.goalValue
            draft.goalUnit = track.goalUnit
            draft.goalEnabled = track.goalValue > 1 || track.goalUnit != HabitUnit.times.rawValue
        }
        
        // Parse recurrence days - HabitDraft default is Set(1...7) if empty in some cases,
        // but here we faithfully use what's in the domain model.
        if draft.selectedDays.isEmpty {
            draft.selectedDays = Set(1...7)
        }
        
        // Parse reminder data
        if let reminder = habit.reminders.first {
            draft.reminderOn = reminder.enabled
            draft.reminderAt = reminder.atTime.toDateComponents()
            
            #if DEBUG
            print("📅 [HabitService] Loaded reminder: enabled=\(draft.reminderOn), at_time=\(reminder.atTime.asString)")
            #endif
        }
        
        // Load vision group info if present
        if let vgId = habit.visionGroupId {
            // Fetch vision group details
            if let group = try? await self.visionRepository.fetchVisionGroup(id: vgId) {
                draft.visionTag = group.name
                draft.visionEmoji = group.emoji
            }
        }
        
        // Cache and return
        await Self.draftCache.set(draft, for: id)
        return draft
    }
    
    // MARK: Insert
    func createHabit(from draft: HabitDraft) async throws -> Habit {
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
            "user_id": AnyCodable(payload.user_id),
            "title": AnyCodable(payload.title as Any),
            "emoji": AnyCodable(payload.emoji as Any),
            "frequency_type": AnyCodable(payload.frequency_type as Any),
            "habit_type": AnyCodable(payload.habit_type as Any),
            "timezone": AnyCodable(payload.timezone as Any),
            "vision_group_id": AnyCodable(payload.vision_group_id as Any)
        ]

        let createdDTO = try await self.habitRepository.insertHabit(payload: habitPayload)

        // Run auxiliary operations in parallel for speed
        // These are independent and can execute concurrently
        try await withThrowingTaskGroup(of: Void.self) { group in
            // 1. Auxiliary rows (schedule/timer/track goal + persist type)
            group.addTask {
                try await self.upsertAuxiliaryRows(for: createdDTO.id, with: sanitizedDraft, createdType: sanitizedDraft.type)
            }

            // 2. Recurrence (frequency + days)
            group.addTask {
                try await self.upsertRecurrence(for: createdDTO.id, selectedDays: sanitizedDraft.selectedDays)
            }

            // 3. Reminder
            group.addTask {
                try await self.upsertReminder(for: createdDTO.id, with: sanitizedDraft)
            }

            // Wait for all tasks to complete
            try await group.waitForAll()
        }

        return try await self.habitRepository.fetchHabit(id: createdDTO.id)
    }

    // MARK: Update
    /// Updates an existing habit row by id with fields from the draft.
    func updateHabit(id: UUID, from draft: HabitDraft) async throws -> Habit {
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
            case .timer: try await self.habitRepository.deleteHabitTimer(habitId: id)
            case .schedule: try await self.habitRepository.deleteHabitSchedule(habitId: id)
            case .track: try await self.habitRepository.deleteHabitTrackGoal(habitId: id)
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

        _ = try await self.habitRepository.updateHabit(id: id, payload: habitPayload)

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
        await Self.invalidateCache(for: id)

        return try await self.habitRepository.fetchHabit(id: id)
    }
    
    /// Fetches the current habit type from the database
    private func fetchCurrentHabitType(id: UUID) async throws -> HabitType? {
        let habit = try await self.habitRepository.fetchHabit(id: id)
        return habit.habitType
    }
    
    /// Clears the habit_type to NULL (used during type changes)
    private func clearHabitType(id: UUID) async throws {
        _ = try await self.habitRepository.updateHabit(id: id, payload: ["habit_type": AnyCodable(NSNull())])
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

    // MARK: - Helpers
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
        let existing = try await self.habitRepository.fetchHabitSchedule(habitId: habitId)
        if existing != nil {
            _ = try await self.habitRepository.updateHabitSchedule(schedule, habitId: habitId)
        } else {
            _ = try await self.habitRepository.createHabitSchedule(schedule, habitId: habitId)
        }
    }

    private func upsertTimer(habitId: UUID, seconds: Int) async throws {
        let timer = Habit.TimerData(durationSeconds: seconds)
        
        // Check if timer exists - create or update accordingly
        let existing = try await self.habitRepository.fetchHabitTimer(habitId: habitId)
        if existing != nil {
            _ = try await self.habitRepository.updateHabitTimer(timer, habitId: habitId)
        } else {
            _ = try await self.habitRepository.createHabitTimer(timer, habitId: habitId)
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
        let existing = try await self.habitRepository.fetchHabitTrackGoal(habitId: habitId)
        if existing != nil {
            _ = try await self.habitRepository.updateHabitTrackGoal(trackGoal, habitId: habitId)
        } else {
            _ = try await self.habitRepository.createHabitTrackGoal(trackGoal, habitId: habitId)
        }
    }

    private func persistHabitType(_ type: HabitType, habitId: UUID) async throws {
        _ = try await self.habitRepository.updateHabit(id: habitId, payload: ["habit_type": AnyCodable(type.rawValue)])
#if DEBUG
        let verify = try await self.habitRepository.fetchHabit(id: habitId)
        if verify.habitType != type {
            assertionFailure("Habit type persistence mismatch: expected \(type.rawValue) got \(verify.habitType.rawValue)")
        }
#endif
    }

    private func ensureTrackGoalExists(habitId: UUID) async throws {
        _ = try await self.habitRepository.fetchHabitTrackGoal(habitId: habitId)
    }

    private func requiresAuxiliaryRow(for type: HabitType) -> Bool {
        switch type {
        case .schedule, .timer, .track:
            return true
        }
    }

    private func upsertRecurrence(for habitId: UUID, selectedDays: Set<Int>) async throws {
        let freqStr = HabitInsertPayload.frequencyType(from: selectedDays) ?? "daily"
        let frequency = PublicSchema.FrequencyType(rawValue: freqStr) ?? .daily
        
        let recurrence = Habit.RecurrenceData(frequency: frequency, days: selectedDays)
        _ = try await self.habitRepository.updateHabitRecurrence(recurrence, habitId: habitId)
    }

    /// Upserts or deletes the reminder for a habit based on the draft settings.
    private func upsertReminder(for habitId: UUID, with draft: HabitDraft) async throws {
        // If reminder is off, delete any existing reminder
        guard draft.reminderOn else {
            try await self.habitRepository.deleteHabitReminders(habitId: habitId)
            #if DEBUG
            print("🗑️ [HabitService] Deleted reminder for habit \(habitId)")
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
            print("⚠️ [HabitService] Failed to create time string for reminder")
            #endif
            return
        }

        // Standard approach: delete existing by habitId (cleanup) then create new
        try await self.habitRepository.deleteHabitReminders(habitId: habitId)
        
        let reminder = Habit.ReminderData(id: UUID(), atTime: atTime, enabled: true)
        _ = try await self.habitRepository.createHabitReminder(reminder, habitId: habitId)
        
        #if DEBUG
        print("📅 [HabitService] Created reminder for habit \(habitId): at_time=\(atTime.asString)")
        #endif
    }

    // MARK: - Delete

    /// Deletes a habit and all its related data (schedule, timer, track goal, recurrence, occurrences, progress).
    /// Relies on FK cascade for occurrences → progress; removes other children explicitly.
    func deleteHabit(id: UUID) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else { throw ServiceError.notAuthenticated }
        try await self.habitRepository.deleteHabit(id: id)
#if DEBUG
        print("✅ [HabitService] Deleted habit \(id) and all related data")
#endif
    }
}

private actor HabitDraftCache {
    private var storage: [UUID: (draft: HabitDraft, timestamp: Date)] = [:]

    func getValid(id: UUID, ttl: TimeInterval) -> HabitDraft? {
        guard let entry = storage[id],
              Date().timeIntervalSince(entry.timestamp) < ttl else {
            return nil
        }
        return entry.draft
    }

    func set(_ draft: HabitDraft, for id: UUID) {
        storage[id] = (draft: draft, timestamp: Date())
    }

    func invalidate(id: UUID) {
        storage.removeValue(forKey: id)
    }
}

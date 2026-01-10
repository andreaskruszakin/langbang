import Foundation
import Supabase

/// Thin service responsible for creating and updating habit-like records
/// in the existing `public.habits` table. This keeps habit creation
/// logic out of views and allows unit testing in isolation.
final class HabitService {
    private let habitRepository: HabitRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol
    private let getCurrentUserId: () -> UUID?
    
    /// Simple in-memory cache for habit drafts (keyed by habit ID)
    private static var draftCache: [UUID: (draft: HabitDraft, timestamp: Date)] = [:]
    private static let cacheTTL: TimeInterval = 300 // 5 minutes
    
    static func invalidateCache(for id: UUID) {
        draftCache.removeValue(forKey: id)
    }

    init(
        habitRepository: HabitRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.habitRepository,
        visionRepository: VisionRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.visionRepository,
        getCurrentUserId: @escaping () -> UUID? = { SupabaseManager.shared.currentUser?.id }
    ) {
        self.habitRepository = habitRepository
        self.visionRepository = visionRepository
        self.getCurrentUserId = getCurrentUserId
    }

    // MARK: List
    func listHabits() async throws -> [HabitRow] {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        return try await self.habitRepository.fetchHabits(userId: userId)
    }

    // MARK: Read
    func readHabit(id: UUID) async throws -> HabitRow? {
        return try await self.habitRepository.fetchHabit(id: id)
    }
    
    // MARK: - Load for Edit
    /// Loads all habit data needed for editing, including schedule/timer/track, recurrence, reminder, and vision.
    /// Returns a fully populated HabitDraft ready for the edit view.
    /// Uses caching for instant loading when data is fresh.
    func loadHabitForEdit(id: UUID) async throws -> HabitDraft {
        // Check cache first
        if let cached = Self.draftCache[id],
           Date().timeIntervalSince(cached.timestamp) < Self.cacheTTL {
            #if DEBUG
            print("✅ [HabitService] Using cached draft for habit \(id)")
            #endif
            return cached.draft
        }
        
        // Fetch all data in parallel for speed
        async let habitResult = self.habitRepository.fetchHabit(id: id)
        async let scheduleResult = self.habitRepository.fetchHabitSchedule(habitId: id)
        async let timerResult = self.habitRepository.fetchHabitTimer(habitId: id)
        async let trackResult = self.habitRepository.fetchHabitTrackGoal(habitId: id)
        async let recurrenceResult = self.habitRepository.fetchHabitRecurrenceDays(habitId: id)
        async let reminderResult = self.habitRepository.fetchHabitReminder(habitId: id)
        
        // Await all results
        let (habitRow, scheduleRow, timerRow, trackRow, dayRows, reminderRow) = try await (
            habitResult, scheduleResult, timerResult, trackResult, recurrenceResult, reminderResult
        )
        
        guard let habit = habitRow else {
            throw ServiceError.invalidPayload
        }
        
        let title = habit.title ?? ""
        let emoji = habit.emoji
        let habitTypeStr = habit.habit_type ?? "schedule"
        let timezone = habit.timezone
        
        let habitType: HabitType = {
            switch habitTypeStr {
            case "track": return .track
            case "timer": return .timer
            default: return .schedule
            }
        }()
        
        // Parse schedule data
        var fromTime: DateComponents?
        var toTime: DateComponents?
        if let schedule = scheduleRow {
            fromTime = parseTimeString(schedule.from_time)
            toTime = parseTimeString(schedule.to_time)
        }
        
        // Parse timer data
        var durationSeconds: Int?
        if let timer = timerRow {
            durationSeconds = timer.duration_seconds
        }
        
        // Parse track goal data
        var goalEnabled = false
        var goalValue: Int?
        var goalUnit: String?
        if let track = trackRow {
            goalValue = track.goal_value
            goalUnit = track.goal_unit
            // Consider goal enabled if value > 1 or unit is not "times"
            goalEnabled = (goalValue ?? 1) > 1 || (goalUnit != nil && goalUnit != "times")
        }
        
        // Parse recurrence days
        var selectedDays: Set<Int> = Set(dayRows.map { Int($0.dow) })
        // If no specific days, default to all days (daily)
        if selectedDays.isEmpty {
            selectedDays = Set(1...7)
        }
        
        // Parse reminder data
        var reminderOn = false
        var reminderAt: DateComponents?
        if let reminder = reminderRow {
            reminderOn = reminder.enabled
            reminderAt = parseTimeString(reminder.at_time)
            
            #if DEBUG
            print("📅 [HabitService] Loaded reminder: enabled=\(reminderOn), at_time=\(reminder.at_time)")
            #endif
        }
        
        // Load vision group info if present
        var visionId: UUID?
        var visionTag: String?
        var visionEmoji: String?
        
        if let vgId = habit.vision_group_id {
            visionId = vgId
            
            // Fetch vision group details
            if let group = try? await self.visionRepository.fetchVisionGroupMeta(id: vgId) {
                visionTag = group.name
                visionEmoji = group.emoji
            }
        }
        
        // Create the draft with all loaded data
        let draft = HabitDraft(
            existingHabitId: id,
            name: title,
            emoji: emoji,
            type: habitType,
            selectedDays: selectedDays,
            reminderOn: reminderOn,
            reminderAt: reminderAt,
            timezone: timezone,
            visionId: visionId,
            visionTag: visionTag,
            visionEmoji: visionEmoji,
            fromTime: fromTime,
            toTime: toTime,
            goalEnabled: goalEnabled,
            goalValue: goalValue,
            goalUnit: goalUnit,
            durationSeconds: durationSeconds
        )
        
        // Cache for instant loading on subsequent opens
        Self.draftCache[id] = (draft, Date())
        
        #if DEBUG
        print("✅ [HabitService] Loaded and cached draft for habit \(id)")
        #endif
        
        return draft
    }
    
    /// Parses a time string (HH:mm:ss or HH:mm) into DateComponents with hour and minute.
    private func parseTimeString(_ timeStr: String?) -> DateComponents? {
        guard let timeStr = timeStr else { return nil }
        let parts = timeStr.split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return nil }
        return DateComponents(hour: hour, minute: minute)
    }

    // MARK: Insert
    func createHabit(from draft: HabitDraft) async throws -> DBHabit {
        guard let userId = getCurrentUserId() else {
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

        let created = try await self.habitRepository.insertHabit(payload: habitPayload)

        // Run auxiliary operations in parallel for speed
        // These are independent and can execute concurrently
        try await withThrowingTaskGroup(of: Void.self) { group in
            // 1. Auxiliary rows (schedule/timer/track goal + persist type)
            group.addTask {
                try await self.upsertAuxiliaryRows(for: created.id, with: sanitizedDraft, createdType: sanitizedDraft.type)
            }

            // 2. Recurrence (frequency + days)
            group.addTask {
                try await self.upsertRecurrence(for: created.id, selectedDays: sanitizedDraft.selectedDays)
            }

            // 3. Reminder
            group.addTask {
                try await self.upsertReminder(for: created.id, with: sanitizedDraft)
            }

            // Wait for all tasks to complete
            try await group.waitForAll()
        }

        return created
    }

    // MARK: Update
    /// Updates an existing habit row by id with fields from the draft.
    func updateHabit(id: UUID, from draft: HabitDraft) async throws -> DBHabit {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }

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
            try await self.habitRepository.deleteAuxiliaryRows(habitId: id, type: old.rawValue)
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

        let updated = try await self.habitRepository.updateHabit(id: id, payload: habitPayload)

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
        Self.invalidateCache(for: id)

        return updated
    }
    
    /// Fetches the current habit type from the database
    private func fetchCurrentHabitType(id: UUID) async throws -> HabitType? {
        if let row = try await self.habitRepository.fetchHabit(id: id), let rawType = row.habit_type {
            return HabitType(rawValue: rawType)
        }
        return nil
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

        // Resolve or create the per-user default vision group via the shared manager.
        let defaultVision = try await SupabaseManager.shared.visionGroupsService.ensureDefaultVisionGroup()
        result.visionId = defaultVision.id

        if (result.visionTag?.isEmpty ?? true) {
            result.visionTag = defaultVision.name
        }
        if (result.visionEmoji?.isEmpty ?? true) {
            result.visionEmoji = defaultVision.emoji ?? VisionGroupsService.defaultVisionEmoji
        }

        return result
    }

    private func upsertAuxiliaryRows(for habitId: UUID, with draft: HabitDraft, createdType: HabitType) async throws {
        // Run type-specific upsert and type persistence in parallel
        try await withThrowingTaskGroup(of: Void.self) { group in
        switch createdType {
        case .schedule:
                group.addTask { try await self.upsertSchedule(habitId: habitId, draft: draft) }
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

    private func upsertSchedule(habitId: UUID, draft: HabitDraft) async throws {
        guard let from = HabitInsertPayload.timeString(from: draft.fromTime),
              let to = HabitInsertPayload.timeString(from: draft.toTime) else {
            throw ServiceError.invalidPayload
        }
        try await self.habitRepository.upsertHabitSchedule(habitId: habitId, fromTime: from, toTime: to)
    }

    private func upsertTimer(habitId: UUID, seconds: Int) async throws {
        try await self.habitRepository.upsertHabitTimer(habitId: habitId, seconds: seconds)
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

        try await self.habitRepository.upsertHabitTrackGoal(habitId: habitId, goalValue: goalValue, goalUnit: unit)
    }

    private func persistHabitType(_ type: HabitType, habitId: UUID) async throws {
        _ = try await self.habitRepository.updateHabit(id: habitId, payload: ["habit_type": AnyCodable(type.rawValue)])
#if DEBUG
        let verify = try await self.habitRepository.fetchHabit(id: habitId)
        if let raw = verify?.habit_type, raw != type.rawValue {
            assertionFailure("Habit type persistence mismatch: expected \(type.rawValue) got \(raw)")
        }
#endif
    }

    private func ensureTrackGoalExists(habitId: UUID) async throws {
        let result = try await self.habitRepository.fetchHabitTrackGoal(habitId: habitId)
#if DEBUG
        if result == nil {
            assertionFailure("Missing habit_track_goal row for habit \(habitId)")
        }
#endif
    }

    private func requiresAuxiliaryRow(for type: HabitType) -> Bool {
        switch type {
        case .schedule, .timer, .track:
            return true
        }
    }

    private func upsertRecurrence(for habitId: UUID, selectedDays: Set<Int>) async throws {
        let frequency = HabitInsertPayload.frequencyType(from: selectedDays) ?? "daily"

        // Run recurrence upsert and days replacement in parallel
        // The days table has a FK to habit_id, not to habit_recurrences, so these can run concurrently
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await self.habitRepository.upsertHabitRecurrence(habitId: habitId, frequency: frequency)
            }

            group.addTask {
                try await self.replaceRecurrenceDays(for: habitId, with: selectedDays)
            }

            try await group.waitForAll()
        }
    }

    private func replaceRecurrenceDays(for habitId: UUID, with days: Set<Int>) async throws {
        let normalized = days.sorted()
        let dows = normalized.count > 0 && normalized.count < 7 ? normalized.map { Int16($0) } : []
        try await self.habitRepository.replaceHabitRecurrenceDays(habitId: habitId, dows: dows)
    }

    /// Upserts or deletes the reminder for a habit based on the draft settings.
    private func upsertReminder(for habitId: UUID, with draft: HabitDraft) async throws {
        // If reminder is off, delete any existing reminder
        guard draft.reminderOn else {
            try await self.habitRepository.deleteHabitReminder(habitId: habitId)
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
        
        guard let atTime = HabitInsertPayload.timeString(from: time) else {
            #if DEBUG
            print("⚠️ [HabitService] Failed to create time string for reminder")
            #endif
            return
        }

        try await self.habitRepository.upsertHabitReminder(habitId: habitId, atTime: atTime, enabled: true)
        #if DEBUG
        print("📅 [HabitService] Upserted reminder for habit \(habitId): at_time=\(atTime)")
        #endif
    }

    // MARK: - Delete

    /// Deletes a habit and all its related data (schedule, timer, track goal, recurrence, occurrences, progress).
    /// Relies on FK cascade for occurrences → progress; removes other children explicitly.
    func deleteHabit(id: UUID) async throws {
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }
        try await self.habitRepository.deleteHabit(id: id)
#if DEBUG
        print("✅ [HabitService] Deleted habit \(id) and all related data")
#endif
    }
}



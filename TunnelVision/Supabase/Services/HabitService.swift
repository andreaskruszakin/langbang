import Foundation
import Supabase

/// Thin service responsible for creating and updating habit-like records
/// in the existing `public.habits` table. This keeps habit creation
/// logic out of views and allows unit testing in isolation.
final class HabitService {
    private let client: SupabaseClient
    private let getCurrentUserId: () -> UUID?

    init(client: SupabaseClient, getCurrentUserId: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUserId = getCurrentUserId
    }

    // MARK: List
    func listHabits() async throws -> [HabitRow] {
        guard let userId = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        let res = try await client.from("habits")
            .select()
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode([HabitRow].self, from: res.data)
    }

    // MARK: Read
    func readHabit(id: UUID) async throws -> HabitRow? {
        let res = try await client.from("habits")
            .select()
            .eq("id", value: id.uuidString)
            .limit(1)
            .single()
            .execute()
        let decoder = JSONDecoder.tv()
        return try decoder.decode(HabitRow?.self, from: res.data)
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

        let response = try await client
            .from("habits")
            .insert(payload)
            .select()
            .single()
            .execute()

        let created = try JSONDecoder.tv().decode(DBHabit.self, from: response.data)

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

        let shouldClearHabitType = requiresAuxiliaryRow(for: sanitizedDraft.type)
        let payload = HabitUpdatePayload(draft: sanitizedDraft, clearHabitType: shouldClearHabitType)

        let response = try await client
            .from("habits")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()

        let updated = try JSONDecoder.tv().decode(DBHabit.self, from: response.data)

        // Run auxiliary operations in parallel
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await self.upsertAuxiliaryRows(for: id, with: sanitizedDraft, createdType: sanitizedDraft.type)
            }
            group.addTask {
                try await self.upsertRecurrence(for: id, selectedDays: sanitizedDraft.selectedDays)
            }
            group.addTask {
                try await self.upsertReminder(for: id, with: sanitizedDraft)
            }
            try await group.waitForAll()
        }

        return updated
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
    /// "Foundation" group and attach its id (and label/emoji) to the draft.
    private func resolvedDraftWithVision(from draft: HabitDraft, userId: UUID) async throws -> HabitDraft {
        var result = draft.ensuringDefaultEmoji()

        guard result.visionId == nil else { return result }

        // Resolve or create the per-user Foundation group via the shared manager.
        let foundation = try await SupabaseManager.shared.visionGroupsService.ensureFoundationGroup()
        result.visionId = foundation.id

        if (result.visionTag?.isEmpty ?? true) {
            result.visionTag = foundation.name
        }
        if (result.visionEmoji?.isEmpty ?? true) {
            result.visionEmoji = foundation.emoji ?? "🪨"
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
        struct Payload: Encodable { let habit_id: String; let from_time: String; let to_time: String }
        try await client.from("habit_schedule")
            .upsert(Payload(habit_id: habitId.uuidString, from_time: from, to_time: to), onConflict: "habit_id")
            .execute()
    }

    private func upsertTimer(habitId: UUID, seconds: Int) async throws {
        struct Payload: Encodable { let habit_id: String; let duration_seconds: Int }
        _ = try await client.from("habit_timer")
            .upsert(Payload(habit_id: habitId.uuidString, duration_seconds: seconds), onConflict: "habit_id")
            .execute()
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

        struct Payload: Encodable { let habit_id: String; let goal_value: Int; let goal_unit: String }
        try await client.from("habit_track_goal")
            .upsert(Payload(habit_id: habitId.uuidString, goal_value: goalValue, goal_unit: unit), onConflict: "habit_id")
            .execute()
    }

    private func persistHabitType(_ type: HabitType, habitId: UUID) async throws {
        struct UpdateType: Encodable { let habit_type: String }
        try await client.from("habits")
            .update(UpdateType(habit_type: type.rawValue))
            .eq("id", value: habitId.uuidString)
            .execute()
#if DEBUG
        let verify = try await client.from("habits")
            .select("habit_type")
            .eq("id", value: habitId.uuidString)
            .single()
            .execute()
        if let dict = try? JSONSerialization.jsonObject(with: verify.data) as? [String: Any],
           let raw = dict["habit_type"] as? String,
           raw != type.rawValue {
            assertionFailure("Habit type persistence mismatch: expected \(type.rawValue) got \(raw)")
        }
#endif
    }

    private func ensureTrackGoalExists(habitId: UUID) async throws {
        let result = try await client.from("habit_track_goal")
            .select("habit_id")
            .eq("habit_id", value: habitId.uuidString)
            .limit(1)
            .execute()
#if DEBUG
        if let arr = try? JSONSerialization.jsonObject(with: result.data) as? [[String: Any]], arr.isEmpty {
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
        struct Recurrence: Encodable { let habit_id: String; let frequency: String }
                try await self.client.from("habit_recurrences")
            .upsert(Recurrence(habit_id: habitId.uuidString, frequency: frequency), onConflict: "habit_id")
            .execute()
            }

            group.addTask {
                try await self.replaceRecurrenceDays(for: habitId, with: selectedDays)
            }

            try await group.waitForAll()
        }
    }

    private func replaceRecurrenceDays(for habitId: UUID, with days: Set<Int>) async throws {
        _ = try await client.from("habit_recurrence_days")
            .delete()
            .eq("habit_id", value: habitId.uuidString)
            .execute()

        let normalized = days.sorted()
        guard normalized.count > 0 && normalized.count < 7 else { return }
        struct Day: Encodable { let habit_id: String; let dow: Int16 }
        let rows = normalized.map { Day(habit_id: habitId.uuidString, dow: Int16($0)) }
        try await client.from("habit_recurrence_days").insert(rows).execute()
    }

    /// Upserts or deletes the reminder for a habit based on the draft settings.
    private func upsertReminder(for habitId: UUID, with draft: HabitDraft) async throws {
        let habitIdStr = habitId.uuidString

        // If reminder is off, delete any existing reminder
        guard draft.reminderOn else {
            _ = try? await client.from("habit_reminders")
                .delete()
                .eq("habit_id", value: habitIdStr)
                .execute()
            return
        }

        // Get the time from reminderAt or fallback to fromTime (for schedule habits)
        guard let time = draft.reminderAt ?? draft.fromTime,
              let atTime = HabitInsertPayload.timeString(from: time) else {
            return
        }

        struct Reminder: Encodable {
            let habit_id: String
            let at_time: String
            let enabled: Bool
        }

        _ = try? await client.from("habit_reminders")
            .upsert(
                Reminder(habit_id: habitIdStr, at_time: atTime, enabled: true),
                onConflict: "habit_id"
            )
            .execute()
    }

    // MARK: - Delete

    /// Deletes a habit and all its related data (schedule, timer, track goal, recurrence, occurrences, progress).
    /// This handles FK constraints by deleting child rows first, then the parent habit.
    func deleteHabit(id: UUID) async throws {
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }

        let habitIdStr = id.uuidString

        // Delete child tables in order (most dependent first)
        // These may fail silently if no rows exist, which is fine

        // 1. Delete progress records (depends on occurrences)
        _ = try? await client.from("habit_progress")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 2. Delete occurrences
        _ = try? await client.from("habit_occurrences")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 3. Delete recurrence days
        _ = try? await client.from("habit_recurrence_days")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 4. Delete recurrence
        _ = try? await client.from("habit_recurrences")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 5. Delete type-specific tables
        _ = try? await client.from("habit_schedule")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        _ = try? await client.from("habit_timer")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        _ = try? await client.from("habit_track_goal")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 6. Delete reminders
        _ = try? await client.from("habit_reminders")
            .delete()
            .eq("habit_id", value: habitIdStr)
            .execute()

        // 7. Finally, delete the habit itself (this one must succeed)
        try await client.from("habits")
            .delete()
            .eq("id", value: habitIdStr)
            .execute()

#if DEBUG
        print("✅ [HabitService] Deleted habit \(id) and all related data")
#endif
    }
}



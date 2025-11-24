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

        let sanitizedDraft = try await resolvedDraftWithVision(from: draft, userId: userId)

        // For 'timer', insert the base habit first without the type, then upsert timer row, then set type.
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

        // Insert auxiliary rows depending on type
        try await upsertAuxiliaryRows(for: created.id, with: sanitizedDraft, createdType: sanitizedDraft.type)

        // Recurrence (frequency + days)
        try await upsertRecurrence(for: created.id, selectedDays: sanitizedDraft.selectedDays)

        // Reminder
        if sanitizedDraft.reminderOn {
            if let time = sanitizedDraft.reminderAt ?? sanitizedDraft.fromTime,
               let at = HabitInsertPayload.timeString(from: time) {
                struct Reminder: Encodable { let habit_id: String; let at_time: String; let enabled: Bool }
                _ = try? await client.from("habit_reminders")
                    .insert(Reminder(habit_id: created.id.uuidString, at_time: at, enabled: true))
                    .execute()
            }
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
        try await upsertAuxiliaryRows(for: id, with: sanitizedDraft, createdType: sanitizedDraft.type)
        try await upsertRecurrence(for: id, selectedDays: sanitizedDraft.selectedDays)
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
        switch createdType {
        case .schedule:
            try await upsertSchedule(habitId: habitId, draft: draft)
            try await persistHabitType(.schedule, habitId: habitId)
        case .timer:
            let seconds = draft.durationSeconds ?? 0
            try await upsertTimer(habitId: habitId, seconds: seconds)
            try await persistHabitType(.timer, habitId: habitId)
        case .track:
            try await upsertTrackGoal(habitId: habitId, draft: draft)
            try await ensureTrackGoalExists(habitId: habitId)
            try await persistHabitType(.track, habitId: habitId)
        }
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
        let goalValue = max(0, draft.goalValue ?? 0)
        let defaultUnit = HabitUnit.times.rawValue
        let unit = (draft.goalUnit?.isEmpty ?? true) ? defaultUnit : (draft.goalUnit ?? defaultUnit)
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
        struct Recurrence: Encodable { let habit_id: String; let frequency: String }
        try await client.from("habit_recurrences")
            .upsert(Recurrence(habit_id: habitId.uuidString, frequency: frequency), onConflict: "habit_id")
            .execute()
        try await replaceRecurrenceDays(for: habitId, with: selectedDays)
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
}



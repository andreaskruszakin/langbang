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

        // For 'timer', insert the base habit first without the type, then upsert timer row, then set type.
        var payload = HabitInsertPayload(userId: userId, draft: draft)
        if draft.type == .timer || draft.type == .track { payload.habit_type = nil }

        let response = try await client
            .from("habits")
            .insert(payload)
            .select()
            .single()
            .execute()

        let created = try JSONDecoder.tv().decode(DBHabit.self, from: response.data)

        // Insert auxiliary rows depending on type
        try await upsertAuxiliaryRows(for: created.id, with: draft, createdType: draft.type)

        // Recurrence + days
        if let freq = HabitInsertPayload.frequencyType(from: draft.selectedDays) {
            struct Recurrence: Encodable { let habit_id: String; let frequency: String }
            _ = try? await client.from("habit_recurrences")
                .insert(Recurrence(habit_id: created.id.uuidString, frequency: freq))
                .execute()
            if freq == "weekly" || freq == "custom" {
                struct Day: Encodable { let habit_id: String; let dow: Int16 }
                let rows = draft.selectedDays.sorted().map { Day(habit_id: created.id.uuidString, dow: Int16($0)) }
                if !rows.isEmpty {
                    _ = try? await client.from("habit_recurrence_days").insert(rows).execute()
                }
            }
        }

        // Reminder
        if draft.reminderOn {
            if let time = draft.reminderAt ?? draft.fromTime,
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
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }

        if draft.type == .track {
            try await upsertTrackGoal(habitId: id, draft: draft)
        }

        let payload = HabitUpdatePayload(draft: draft)

        let response = try await client
            .from("habits")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()

        let updated = try JSONDecoder.tv().decode(DBHabit.self, from: response.data)
        try await upsertAuxiliaryRows(for: id, with: draft, createdType: draft.type)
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

        init(draft: HabitDraft) {
            self.title = draft.name
            self.emoji = draft.emoji
            self.frequency_type = HabitInsertPayload.frequencyType(from: draft.selectedDays)
            self.habit_type = draft.type.rawValue
            self.timezone = draft.timezone
            self.vision_group_id = draft.visionId?.uuidString
        }
    }

    // MARK: - Helpers
    private func upsertAuxiliaryRows(for habitId: UUID, with draft: HabitDraft, createdType: HabitType) async throws {
        switch createdType {
        case .schedule:
            if let from = HabitInsertPayload.timeString(from: draft.fromTime),
               let to = HabitInsertPayload.timeString(from: draft.toTime) {
                struct Insert: Encodable { let habit_id: String; let from_time: String; let to_time: String }
                _ = try await client.from("habit_schedule")
                    .upsert(Insert(habit_id: habitId.uuidString, from_time: from, to_time: to), onConflict: "habit_id")
                    .execute()
            }
        case .timer:
            let seconds = draft.durationSeconds ?? 0
            try await upsertTimer(habitId: habitId, seconds: seconds)
            try await persistHabitType(.timer, habitId: habitId)
        case .track:
            try await upsertTrackGoal(habitId: habitId, draft: draft)
            try await ensureTrackGoalExists(habitId: habitId)
            try await persistHabitType(.track, habitId: habitId)
        default:
            break
        }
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
}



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
    func createHabit(from draft: HabitDraft) async throws -> VisionModel {
        guard let userId = getCurrentUserId() else {
            throw ServiceError.notAuthenticated
        }

        let payload = try VisionInsertPayload(userId: userId, draft: draft)

        let response = try await client
            .from("habits")
            .insert(payload)
            .select()
            .single()
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let s = try container.decode(String.self)
            return ISO8601DateFormatter().date(from: s) ?? Date()
        }
        return try decoder.decode(VisionModel.self, from: response.data)
    }

    // MARK: Update
    /// Updates an existing habit row by id with fields from the draft.
    func updateHabit(id: UUID, from draft: HabitDraft) async throws -> VisionModel {
        guard getCurrentUserId() != nil else { throw ServiceError.notAuthenticated }

        let payload = VisionUpdatePayload(draft: draft)

        let response = try await client
            .from("habits")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let s = try container.decode(String.self)
            return ISO8601DateFormatter().date(from: s) ?? Date()
        }
        return try decoder.decode(VisionModel.self, from: response.data)
    }

    // MARK: DTO (existing insert/update payloads)
    private struct VisionInsertPayload: Encodable {
        // Base
        let user_id: String
        let identity: String
        let action: String
        let days: [Int]?
        let reminder_on: Bool
        let reminder_at: String?
        let title: String?
        let emoji: String?
        let goal_value: Int?
        let goal_unit: String?
        let frequency_type: String?

        // Habit specific
        let habit_type: String?
        let from_time: String?
        let to_time: String?
        let duration_seconds: Int?
        let goal_enabled: Bool?
        let timezone: String?

        init(userId: UUID, draft: HabitDraft) throws {
            self.user_id = userId.uuidString
            self.identity = "habit"
            self.action = draft.name
            self.days = draft.selectedDays.isEmpty ? nil : Array(draft.selectedDays).sorted()
            self.reminder_on = draft.reminderOn
            self.reminder_at = Self.timeString(from: draft.reminderAt)
            self.title = draft.name
            self.emoji = draft.emoji
            self.goal_value = draft.goalEnabled ? draft.goalValue : nil
            self.goal_unit = draft.goalEnabled ? (draft.goalUnit?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? draft.goalUnit : nil) : nil
            self.frequency_type = Self.frequencyType(from: draft.selectedDays)

            // Habit specific
            self.habit_type = draft.type.rawValue
            self.from_time = Self.timeString(from: draft.fromTime)
            self.to_time = Self.timeString(from: draft.toTime)
            self.duration_seconds = draft.durationSeconds
            self.goal_enabled = draft.goalEnabled
            self.timezone = draft.timezone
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
            // seconds fixed to 00
            let h = String(format: "%02d", hour)
            let m = String(format: "%02d", minute)
            return "\(h):\(m):00"
        }
    }
    
    private struct VisionUpdatePayload: Encodable {
        let identity: String
        let action: String
        let days: [Int]?
        let reminder_on: Bool
        let reminder_at: String?
        let title: String?
        let emoji: String?
        let goal_value: Int?
        let goal_unit: String?
        let frequency_type: String?
        let habit_type: String?
        let from_time: String?
        let to_time: String?
        let duration_seconds: Int?
        let goal_enabled: Bool?
        let timezone: String?

        init(draft: HabitDraft) {
            self.identity = "habit"
            self.action = draft.name
            self.days = draft.selectedDays.isEmpty ? nil : Array(draft.selectedDays).sorted()
            self.reminder_on = draft.reminderOn
            self.reminder_at = VisionInsertPayload.timeString(from: draft.reminderAt)
            self.title = draft.name
            self.emoji = draft.emoji
            self.goal_value = draft.goalEnabled ? draft.goalValue : nil
            self.goal_unit = draft.goalEnabled ? (draft.goalUnit?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? draft.goalUnit : nil) : nil
            self.frequency_type = VisionInsertPayload.frequencyType(from: draft.selectedDays)
            self.habit_type = draft.type.rawValue
            self.from_time = VisionInsertPayload.timeString(from: draft.fromTime)
            self.to_time = VisionInsertPayload.timeString(from: draft.toTime)
            self.duration_seconds = draft.durationSeconds
            self.goal_enabled = draft.goalEnabled
            self.timezone = draft.timezone
        }
    }
}



import Foundation
import Supabase

// MARK: - Protocol

protocol HabitScheduleAutoStartServiceType {
    func scheduleAutoStart(_ requests: [ScheduleAutoStartRequest]) async
    func markAsReset(habitId: UUID, dayKey: String)
    func clearResetMark(habitId: UUID, dayKey: String)
}

// MARK: - Data types

struct ScheduleAutoStartRequest {
    let habitId: UUID
    let dayKey: String
    let startAt: Date
}

// MARK: - Implementation

final class HabitScheduleAutoStartService: HabitScheduleAutoStartServiceType {
    static let shared = HabitScheduleAutoStartService()
    
    private let client: SupabaseClient
    private let buffer = ScheduleAutoActionBuffer()
    /// Tracks habits that were manually reset - prevents auto-start until user manually starts
    private let resetTracker = ResetCooldownTracker()

    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
    }

    func scheduleAutoStart(_ requests: [ScheduleAutoStartRequest]) async {
        guard !requests.isEmpty else { return }
        for req in requests {
            // Skip if habit was recently reset by user
            let isReset = await resetTracker.isReset(habitId: req.habitId, dayKey: req.dayKey)
            if isReset {
                HabitLogger.debug("auto-start skipped (user reset): habitId=\(req.habitId)")
                continue
            }
            
            let key = "\(req.habitId.uuidString)|\(req.dayKey)"
            let allowed = await buffer.begin(key: key)
            guard allowed else { continue }
            do {
                try await persistStart(for: req)
            } catch {
                HabitLogger.debug("auto-start failed habitId=\(req.habitId) error=\(error)")
            }
            await buffer.finish(key: key)
        }
    }
    
    /// Mark a habit as reset by user - prevents auto-start until clearResetMark is called
    func markAsReset(habitId: UUID, dayKey: String) {
        Task {
            await resetTracker.markReset(habitId: habitId, dayKey: dayKey)
        }
    }
    
    /// Clear the reset mark - allows auto-start again (called when user manually starts)
    func clearResetMark(habitId: UUID, dayKey: String) {
        Task {
            await resetTracker.clearReset(habitId: habitId, dayKey: dayKey)
        }
    }

    // MARK: - Private

    private func persistStart(for request: ScheduleAutoStartRequest) async throws {
        struct StartOccParams: Encodable {
            let habit_id: String
            let day_key: String
            let start_at: String
        }
        let normalizedKey = DayKeyUtils.sanitize(request.dayKey)
        let params = StartOccParams(
            habit_id: request.habitId.uuidString,
            day_key: normalizedKey,
            start_at: HabitDateFormatter.iso8601.string(from: request.startAt)
        )
        do {
            _ = try await client.rpc("start_habit_occurrence", params: params).execute()
        } catch {
            // fallback to direct update/insertion
            let occId = try await fetchOccurrenceId(habitId: request.habitId, dayKey: normalizedKey)
            if let existingId = occId {
                _ = try await client.from("habit_occurrences")
                    .update(["start_at": params.start_at])
                    .eq("id", value: existingId.uuidString)
                    .execute()
            } else {
                struct InsertOcc: Encodable { let habit_id: String; let day_key: String; let start_at: String }
                _ = try await client.from("habit_occurrences")
                    .insert(InsertOcc(habit_id: request.habitId.uuidString, day_key: normalizedKey, start_at: params.start_at))
                    .execute()
            }
        }
    }

    private func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        let res = try await client.from("habit_occurrences")
            .select("id")
            .eq("habit_id", value: habitId.uuidString)
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()
        struct Row: Decodable { let id: UUID }
        return try? JSONDecoder.tv().decode([Row].self, from: res.data).first?.id
    }
}

// MARK: - Buffer actor

private actor ScheduleAutoActionBuffer {
    private var inFlight: Set<String> = []

    func begin(key: String) -> Bool {
        if inFlight.contains(key) { return false }
        inFlight.insert(key)
        return true
    }

    func finish(key: String) {
        inFlight.remove(key)
    }
}

// MARK: - Reset cooldown tracker

/// Tracks habits that were manually reset by the user.
/// Prevents auto-start until the user manually starts the habit again.
private actor ResetCooldownTracker {
    /// Keys are "habitId|dayKey"
    private var resetHabits: Set<String> = []
    
    func markReset(habitId: UUID, dayKey: String) {
        let key = "\(habitId.uuidString)|\(dayKey)"
        resetHabits.insert(key)
        #if DEBUG
        print("🚫 [AutoStart] Marked as reset: \(key)")
        #endif
    }
    
    func clearReset(habitId: UUID, dayKey: String) {
        let key = "\(habitId.uuidString)|\(dayKey)"
        resetHabits.remove(key)
        #if DEBUG
        print("✅ [AutoStart] Cleared reset mark: \(key)")
        #endif
    }
    
    func isReset(habitId: UUID, dayKey: String) -> Bool {
        let key = "\(habitId.uuidString)|\(dayKey)"
        return resetHabits.contains(key)
    }
    
    /// Clear all reset marks (e.g., on new day)
    func clearAll() {
        resetHabits.removeAll()
    }
}

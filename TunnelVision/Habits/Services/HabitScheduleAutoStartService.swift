import Foundation
import Supabase

// MARK: - Protocol

protocol HabitScheduleAutoStartServiceType {
    func scheduleAutoStart(_ requests: [ScheduleAutoStartRequest]) async
}

// MARK: - Data types

struct ScheduleAutoStartRequest {
    let habitId: UUID
    let dayKey: String
    let startAt: Date
}

// MARK: - Implementation

final class HabitScheduleAutoStartService: HabitScheduleAutoStartServiceType {
    private let client: SupabaseClient
    private let buffer = ScheduleAutoActionBuffer()

    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
    }

    func scheduleAutoStart(_ requests: [ScheduleAutoStartRequest]) async {
        guard !requests.isEmpty else { return }
        for req in requests {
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

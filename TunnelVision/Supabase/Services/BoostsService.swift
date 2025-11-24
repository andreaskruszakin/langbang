import Foundation
import Supabase

final class BoostsService {
    private let client: SupabaseClient
    private let getCurrentUser: () -> UUID?

    init(client: SupabaseClient, getCurrentUser: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUser = getCurrentUser
    }

    /// Records a boost event for a vision group and returns the total number of
    /// unique boosters for the target user on the current day.
    ///
    /// The notification pipeline is fully handled on the backend:
    /// - `public.tap_boost(vision_uuid, target_user_uuid, booster_uuid)` inserts
    ///   into `public.boosts` with `ON CONFLICT` safeguards.
    /// - The `notify_boost_insert` trigger on `public.boosts` calls the
    ///   `/sendBoostNotification` Edge Function with the new `boost_id`.
    /// - The Edge Function builds the final push text
    ///   ("David and 2 others boosted ‘…’") and delivers it via Messaging.
    ///
    /// This client simply invokes `tap_boost` and then reads the current
    /// unique booster count so the UI can reflect how many friends have boosted.
    func tapBoost(
        visionGroupId: UUID,
        targetUserId: UUID,
        visionName: String,
        boosterDisplayName: String,
        fallbackHabitId: UUID,
        visionCaptureId: UUID? = nil
    ) async throws -> Int {
        guard let boosterId = getCurrentUser() else { throw ServiceError.notAuthenticated }
        let dayKey = Date().tv_dayKey()
        let habitIds = try await fetchHabitIds(
            visionGroupId: visionGroupId,
            targetUserId: targetUserId,
            fallbackHabitId: fallbackHabitId
        )
        let canonicalHabitId = habitIds.first ?? fallbackHabitId

        struct TapParams: Encodable {
            let vision_uuid: String
            let target_user_uuid: String
            let booster_uuid: String
        }

        let params = TapParams(
            vision_uuid: canonicalHabitId.uuidString,
            target_user_uuid: targetUserId.uuidString,
            booster_uuid: boosterId.uuidString
        )

        _ = try await client.rpc("tap_boost", params: params).execute()

        // After the tap (which may be a no-op if a row already exists for this
        // (vision,user,booster,day) tuple), compute the number of distinct
        // boosters so the client can render an accurate count.
        let total = try await fetchUniqueBoostCount(
            habitIds: habitIds,
            targetUserId: targetUserId,
            dayKey: dayKey
        )
        return total
    }

    /// Returns whether the target user has any incomplete habits for the given vision today.
    func hasIncompleteHabits(visionId: UUID, targetUserId: UUID, date: Date = Date()) async throws -> Bool {
        // Try RPC if present, otherwise return true (conservative, show Boost panel)
        struct IncompleteParams: Encodable { let vision_uuid: String; let user_uuid: String }
        if let res = try? await client
            .rpc("vision_has_incomplete_today", params: IncompleteParams(vision_uuid: visionId.uuidString, user_uuid: targetUserId.uuidString))
            .execute() {
            // Expecting { "has_incomplete": true/false }
            if let obj = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]],
               let first = obj.first,
               let val = first.values.first as? Bool {
                return val
            }
        }
        return true
    }
}

private extension BoostsService {
    struct HabitGroupRow: Decodable { let id: UUID; let vision_group_id: UUID? }

    func fetchHabitIds(visionGroupId: UUID, targetUserId: UUID, fallbackHabitId: UUID) async throws -> [UUID] {
        let res = try await client
            .from("habits")
            .select("id,vision_group_id")
            .eq("user_id", value: targetUserId.uuidString)
            .execute()
        let rows = try JSONDecoder.tv().decode([HabitGroupRow].self, from: res.data)
        let matches = rows.filter { ($0.vision_group_id ?? $0.id) == visionGroupId }
        if matches.isEmpty {
            if let fallback = rows.first(where: { $0.id == fallbackHabitId }) {
                return [fallback.id]
            }
            return [fallbackHabitId]
        }
        return matches.map(\.id)
    }

    func fetchUniqueBoostCount(habitIds: [UUID], targetUserId: UUID, dayKey: String) async throws -> Int {
        guard !habitIds.isEmpty else { return 0 }
        let res = try await client
            .from("boosts")
            .select("booster_id")
            .eq("user_id", value: targetUserId.uuidString)
            .eq("day_key", value: dayKey)
            .in("vision_id", values: habitIds.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let booster_id: UUID }
        let rows = try JSONDecoder.tv().decode([Row].self, from: res.data)
        return Set(rows.map(\.booster_id)).count
    }

    // Note: there is intentionally no client-side push RPC here. New rows in
    // `public.boosts` are observed by the `notify_boost_insert` trigger, which
    // calls the `sendBoostNotification` Edge Function to send push messages.
}



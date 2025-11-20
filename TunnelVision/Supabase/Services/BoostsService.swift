import Foundation
import Supabase

final class BoostsService {
    private let client: SupabaseClient
    private let getCurrentUser: () -> UUID?

    init(client: SupabaseClient, getCurrentUser: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUser = getCurrentUser
    }

    /// Records a boost event for a vision group and returns the total boosters for today.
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
        let habitIds = try await fetchHabitIds(visionGroupId: visionGroupId, targetUserId: targetUserId, fallbackHabitId: fallbackHabitId)
        let canonicalHabitId = habitIds.first ?? fallbackHabitId

        if try await hasExistingBoost(
            habitIds: habitIds,
            boosterId: boosterId,
            targetUserId: targetUserId,
            dayKey: dayKey
        ) {
            return try await fetchUniqueBoostCount(habitIds: habitIds, targetUserId: targetUserId, dayKey: dayKey)
        }

        struct BoostInsert: Encodable {
            let vision_id: String
            let user_id: String
            let booster_id: String
            let day_key: String
            let vision_capture_id: String?
        }
        let payload = BoostInsert(
            vision_id: canonicalHabitId.uuidString,
            user_id: targetUserId.uuidString,
            booster_id: boosterId.uuidString,
            day_key: dayKey,
            vision_capture_id: visionCaptureId?.uuidString
        )
        _ = try await client.from("boosts").insert(payload).execute()

        let total = try await fetchUniqueBoostCount(habitIds: habitIds, targetUserId: targetUserId, dayKey: dayKey)
        await sendBoostPush(
            targetUserId: targetUserId,
            boosterName: boosterDisplayName,
            visionName: visionName,
            totalBoosters: total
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

    func hasExistingBoost(
        habitIds: [UUID],
        boosterId: UUID,
        targetUserId: UUID,
        dayKey: String
    ) async throws -> Bool {
        guard !habitIds.isEmpty else { return false }
        let res = try await client
            .from("boosts")
            .select("id", head: true, count: .exact)
            .eq("booster_id", value: boosterId.uuidString)
            .eq("user_id", value: targetUserId.uuidString)
            .eq("day_key", value: dayKey)
            .in("vision_id", values: habitIds.map { $0.uuidString })
            .execute()
        return (res.count ?? 0) > 0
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

    func sendBoostPush(targetUserId: UUID, boosterName: String, visionName: String, totalBoosters: Int) async {
        guard totalBoosters > 0 else { return }
        let cleanName = boosterName.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = cleanName.isEmpty ? "A friend" : cleanName
        let others = max(0, totalBoosters - 1)
        let intro: String
        switch others {
        case 0: intro = displayName
        case 1: intro = "\(displayName) and 1 other"
        default: intro = "\(displayName) and \(others) others"
        }
        let body = "\(intro) boosted ‘\(visionName)’. Your friends are cheering you on… take a quick photo and keep the streak moving."
        struct PushParams: Encodable {
            let target_user_uuid: String
            let title: String
            let body: String
        }
        let params = PushParams(
            target_user_uuid: targetUserId.uuidString,
            title: "New boost",
            body: body
        )
        do {
            _ = try await client.rpc("send_boost_push", params: params).execute()
        } catch {
#if DEBUG
            print("⚠️ send_boost_push failed: \(error.localizedDescription)")
#endif
        }
    }
}



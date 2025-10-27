import Foundation
import Supabase

final class BoostsService {
    private let client: SupabaseClient
    private let getCurrentUser: () -> UUID?

    init(client: SupabaseClient, getCurrentUser: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUser = getCurrentUser
    }

    /// Records a boost event for a vision (target user's vision).
    func tapBoost(visionId: UUID, targetUserId: UUID) async throws {
        guard let boosterId = getCurrentUser() else { throw ServiceError.notAuthenticated }

        // Prefer RPC if available
        struct TapBoostParams: Encodable { let vision_uuid: String; let target_user_uuid: String; let booster_uuid: String }
        if let _ = try? await client
            .rpc("tap_boost", params: TapBoostParams(vision_uuid: visionId.uuidString, target_user_uuid: targetUserId.uuidString, booster_uuid: boosterId.uuidString))
            .execute() {
            return
        }

        struct BoostInsert: Encodable {
            let vision_id: String
            let user_id: String // owner of the vision being boosted
            let booster_id: String
        }

        let payload = BoostInsert(vision_id: visionId.uuidString, user_id: targetUserId.uuidString, booster_id: boosterId.uuidString)
        _ = try await client.from("boosts").insert(payload).execute()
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



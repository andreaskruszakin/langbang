import Foundation
import Supabase

enum VisionManager {
    static func fetchUserVisions() async throws -> [VisionModel] {
        // Fetch habits (formerly visions) for the current authenticated user
        let manager = SupabaseManager.shared
        guard let uid = manager.currentUser?.id else { return [] }
        let response = try await manager.client.from("habits")
            .select()
            .eq("user_id", value: uid.uuidString)
            .order("created_at", ascending: false)
            .execute()

        return try JSONDecoder.tv().decode([VisionModel].self, from: response.data)
    }

    static func createVision(client: SupabaseClient, model: VisionModel) async throws -> VisionModel {
        let toInsert = model
        let response = try await client.from("habits")
            .insert(toInsert)
            .select()
            .single()
            .execute()

        return try JSONDecoder.tv().decode(VisionModel.self, from: response.data)
    }
}

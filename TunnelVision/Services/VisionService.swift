import Foundation

struct VisionProgress: Identifiable, Equatable {
    let id: UUID
    let title: String
    let emoji: String
    let progress: Double  // 0…1 for today
}

protocol VisionServiceProtocol {
    func fetchUserVisions(_ userId: UUID) async throws -> [VisionProgress]
}

final class VisionService: VisionServiceProtocol {
    static let shared = VisionService()
    private init() {}

    func fetchUserVisions(_ userId: UUID) async throws -> [VisionProgress] {
        // 1) Load all visions for the user
        let models = try await VisionManager.fetchUserVisions()

        // 2) Fetch today's posts by vision_id to compute completion (>=1 post → 1.0)
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? Date()
        let startISO = ISO8601DateFormatter().string(from: start)
        let endISO = ISO8601DateFormatter().string(from: end)

        let res = try await SupabaseManager.shared.client
            .from("posts")
            .select("vision_id,created_at")
            .eq("user_id", value: userId.uuidString)
            .gte("created_at", value: startISO)
            .lt("created_at", value: endISO)
            .execute()

        var todaysVisionIds: Set<String> = []
        if let arr = try? JSONSerialization.jsonObject(with: res.data) as? [[String: Any]] {
            for r in arr { if let vid = r["vision_id"] as? String { todaysVisionIds.insert(vid.lowercased()) } }
        }

        // 3) Map to VisionProgress
        let items: [VisionProgress] = models.map { v in
            let id = v.id ?? UUID()
            let has = todaysVisionIds.contains(id.uuidString.lowercased())
            return VisionProgress(
                id: id,
                title: v.action,
                emoji: v.emoji ?? "",
                progress: has ? 1.0 : 0.0
            )
        }
        return items
    }
}



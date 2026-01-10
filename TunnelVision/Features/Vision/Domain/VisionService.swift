import Foundation

struct VisionProgress: Identifiable, Equatable {
    let id: UUID
    let title: String
    let emoji: String
    let progress: Double  // 0…1 for today
}

protocol VisionServiceProtocol {
//    func fetchUserVisions(_ userId: UUID) async throws -> [VisionProgress]
}

final class VisionService: VisionServiceProtocol {
    static let shared = VisionService()
    private let visionRepository: VisionRepositoryProtocol
    
    private init(visionRepository: VisionRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.visionRepository) {
        self.visionRepository = visionRepository
    }

//    func fetchUserVisions(_ userId: UUID) async throws -> [VisionProgress] {
//        // 1) Load all habits (visions) for the user via HabitService
//        let rows = try await SupabaseManager.shared.habitsService.listHabits()
//
//        // 2) Fetch today's posts by vision_id to compute completion (>=1 post → 1.0)
//        let cal = Calendar.current
//        let start = cal.startOfDay(for: Date())
//        let end = cal.date(byAdding: .day, value: 1, to: start) ?? Date()
//        let startISO = ISO8601DateFormatter().string(from: start)
//        let endISO = ISO8601DateFormatter().string(from: end)
//
//        let rows2 = try await self.visionRepository.fetchPostVisions(userId: userId, startAt: startISO, endAt: endISO)
//
//        var todaysVisionIds: Set<String> = []
//        for r in rows2 { todaysVisionIds.insert(r.vision_id.uuidString.lowercased()) }
//
//        // 3) Map to VisionProgress
//        let items: [VisionProgress] = rows.map { r in
//            let id = r.id ?? UUID()
//            let has = todaysVisionIds.contains(id.uuidString.lowercased())
//            return VisionProgress(
//                id: id,
//                title: r.action,
//                emoji: r.emoji ?? "",
//                progress: has ? 1.0 : 0.0
//            )
//        }
//        return items
//    }
}

extension VisionService: VisionManaging {
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID {
        try await self.visionRepository.upsertVisionGroup(id: visionId, userId: userId, name: name, emoji: emoji)
    }

    func replaceBlocks(for visionId: UUID, payloads: [VisionBlockPayload]) async throws {
        let blocks = payloads.map { (itemType: $0.itemType.rawValue, identifiers: $0.identifiers) }
        try await self.visionRepository.replaceVisionGroupBlocks(visionGroupId: visionId, blocks: blocks)
    }

    func fetchBlocks(for visionId: UUID) async throws -> [VisionBlockPayload] {
        let rows = try await self.visionRepository.fetchVisionGroupBlocks(visionGroupId: visionId)
        #if DEBUG
        print("[VisionService] fetchBlocks visionId=\(visionId) rows=\(rows.count)")
        #endif
        return rows.map { row in
            VisionBlockPayload(
                visionGroupId: row.vision_group_id,
                itemType: VisionBlockItemType(rawValue: row.item_type) ?? .app,
                identifiers: row.identifiers
            )
        }
    }

    func deleteVision(id: UUID) async throws {
        // First, migrate all habits from the deleted vision to the default vision
        // This ensures no habits are left with orphaned vision_group_id
        let fallbackVision = try await SupabaseManager.shared.visionGroupsService.ensureDefaultVisionGroup()
        if fallbackVision.id != id {
            let migratedCount = try await SupabaseManager.shared.habitsCrudService.migrateHabitsToVision(
                from: id,
                to: fallbackVision.id
            )
            #if DEBUG
            print("🔄 [VisionService] Migrated \(migratedCount) habits to fallback vision before deletion")
            #endif
            
            // Notify that habits were updated so views can refresh
            if migratedCount > 0 {
                await MainActor.run {
                    NotificationCenter.default.post(name: .habitUpdated, object: nil)
                }
            }
        }
        
        // Now delete the vision
        try await self.visionRepository.deleteVisionGroup(id: id)
    }
}

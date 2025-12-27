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
        // 1) Load all habits (visions) for the user via HabitService
        let rows = try await SupabaseManager.shared.habitsService.listHabits()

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
        let items: [VisionProgress] = rows.map { r in
            let id = r.id ?? UUID()
            let has = todaysVisionIds.contains(id.uuidString.lowercased())
            return VisionProgress(
                id: id,
                title: r.action,
                emoji: r.emoji ?? "",
                progress: has ? 1.0 : 0.0
            )
        }
        return items
    }
}

extension VisionService: VisionManaging {
    private struct VisionGroupBlockInsert: Encodable {
        let vision_group_id: String
        let item_type: String
        let identifiers: [String]
        let active: Bool
    }

    private struct VisionGroupBlockRow: Decodable {
        let vision_group_id: String
        let item_type: String
        let identifiers: [String]
        let active: Bool?
    }

    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID {
        let client = SupabaseManager.shared.client
        if let visionId {
            _ = try await client
                .from("vision_groups")
                .update([
                    "name": name,
                    "emoji": emoji
                ])
                .eq("id", value: visionId.uuidString)
                .execute()
            return visionId
        } else {
            let newId = UUID()
            _ = try await client
                .from("vision_groups")
                .insert([
                    "id": newId.uuidString,
                    "user_id": userId.uuidString,
                    "name": name,
                    "emoji": emoji
                ])
                .execute()
            return newId
        }
    }

    func replaceBlocks(for visionId: UUID, payloads: [VisionBlockPayload]) async throws {
        let client = SupabaseManager.shared.client
        _ = try await client
            .from("vision_group_blocks")
            .delete()
            .eq("vision_group_id", value: visionId.uuidString)
            .execute()

        guard !payloads.isEmpty else { return }

        let inserts = payloads.map { payload in
            VisionGroupBlockInsert(
                vision_group_id: visionId.uuidString,
                item_type: payload.itemType.rawValue,
                identifiers: payload.identifiers,
                active: true
            )
        }

        _ = try await client
            .from("vision_group_blocks")
            .insert(inserts)
            .execute()
    }

    func fetchBlocks(for visionId: UUID) async throws -> [VisionBlockPayload] {
        let client = SupabaseManager.shared.client
        let res = try await client
            .from("vision_group_blocks")
            .select("vision_group_id,item_type,identifiers,active")
            .eq("vision_group_id", value: visionId.uuidString)
            .execute()
        let rows = try JSONDecoder.tv().decode([VisionGroupBlockRow].self, from: res.data)
        #if DEBUG
        print("[VisionService] fetchBlocks visionId=\(visionId) rows=\(rows.count)")
        #endif
        return rows.map { row in
            VisionBlockPayload(
                visionGroupId: UUID(uuidString: row.vision_group_id) ?? visionId,
                itemType: VisionBlockItemType(rawValue: row.item_type) ?? .app,
                identifiers: row.identifiers
            )
        }
    }

    func deleteVision(id: UUID) async throws {
        let client = SupabaseManager.shared.client
        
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
        _ = try await client
            .from("vision_groups")
            .delete()
            .eq("id", value: id.uuidString)
            .execute()
    }
}

import Supabase
import Foundation

private struct VisionGroupBlockInsert: Encodable {
    let vision_group_id: String
    let item_type: String
    let identifiers: [String]
    let active: Bool
}

public final class VisionRepository: VisionRepositoryProtocol {
    private let client: SupabaseClient
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - Vision Groups
    public func fetchVisionGroupMeta(id: UUID) async throws -> VisionGroupMetaRow? {
        let response = try await client
            .from("vision_groups")
            .select("id,name,emoji")
            .eq("id", value: id.uuidString.lowercased())
            .execute()
        
        let decoder = JSONDecoder.tv()
        let rows = try decoder.decode([VisionGroupMetaRow].self, from: response.data)
        return rows.first
    }

    public func fetchVisionGroupMetas(userId: UUID) async throws -> [VisionGroupMetaRow] {
        let response = try await client
            .from("vision_groups")
            .select("id,user_id,name,emoji")
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: false)
            .execute()
            
        return try JSONDecoder.tv().decode([VisionGroupMetaRow].self, from: response.data)
    }

    public func fetchVisionGroupsByHabits(habits: [HabitHeaderRow]) async throws -> [VisionGroupMetaRow] {
        let ids = Array(Set(habits.compactMap { $0.vision_group_id?.uuidString.lowercased() }))
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("vision_groups")
            .select("id,user_id,name,emoji")
            .in("id", values: ids)
            .execute()
            
        return try JSONDecoder.tv().decode([VisionGroupMetaRow].self, from: response.data)
    }

    public func countVisions(userId: UUID) async throws -> Int {
        let response = try await client
            .from("vision_groups")
            .select("id", head: true, count: .exact)
            .eq("user_id", value: userId.uuidString.lowercased())
            .execute()
        return response.count ?? 0
    }

    public func upsertVisionGroup(id: UUID?, userId: UUID, name: String, emoji: String) async throws -> UUID {
        if let visionId = id {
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

    public func replaceVisionGroupBlocks(visionGroupId: UUID, blocks: [(itemType: String, identifiers: [String])]) async throws {
        _ = try await client
            .from("vision_group_blocks")
            .delete()
            .eq("vision_group_id", value: visionGroupId.uuidString)
            .execute()

        guard !blocks.isEmpty else { return }

        let inserts = blocks.map { block in
            VisionGroupBlockInsert(
                vision_group_id: visionGroupId.uuidString,
                item_type: block.itemType,
                identifiers: block.identifiers,
                active: true
            )
        }

        _ = try await client
            .from("vision_group_blocks")
            .insert(inserts)
            .execute()
    }

    public func fetchVisionGroupBlocks(visionGroupId: UUID) async throws -> [VisionGroupBlockRow] {
        let res = try await client
            .from("vision_group_blocks")
            .select("vision_group_id,item_type,identifiers,active")
            .eq("vision_group_id", value: visionGroupId.uuidString)
            .execute()
            
        return try JSONDecoder.tv().decode([VisionGroupBlockRow].self, from: res.data)
    }

    public func deleteVisionGroup(id: UUID) async throws {
        _ = try await client
            .from("vision_groups")
            .delete()
            .eq("id", value: id.uuidString.lowercased())
            .execute()
    }

    public func fetchVisionGroups(userId: UUID, limit: Int) async throws -> [DBVisionGroup] {
        let response = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: response.data)
    }

    public func fetchVisionGroups(userId: UUID, nameILike: String, limit: Int) async throws -> [DBVisionGroup] {
        let response = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .ilike("name", pattern: nameILike)
            .limit(limit)
            .execute()
            
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: response.data)
    }

    public func fetchVisionGroups(userId: UUID, excludingId: UUID, limit: Int) async throws -> [DBVisionGroup] {
        let response = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString)
            .neq("id", value: excludingId.uuidString)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: response.data)
    }

    public func insertVisionGroup(userId: UUID, name: String, emoji: String?) async throws -> DBVisionGroup {
        struct Insert: Encodable {
            let user_id: String
            let name: String
            let emoji: String?
        }
        let payload = Insert(user_id: userId.uuidString, name: name, emoji: emoji)
        let response = try await client
            .from("vision_groups")
            .insert(payload)
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBVisionGroup.self, from: response.data)
    }

    public func updateVisionGroup(id: UUID, name: String, emoji: String?) async throws -> DBVisionGroup {
        struct Update: Encodable {
            let name: String
            let emoji: String?
        }
        let payload = Update(name: name, emoji: emoji)
        let response = try await client
            .from("vision_groups")
            .update(payload)
            .eq("id", value: id.uuidString)
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(DBVisionGroup.self, from: response.data)
    }

    // MARK: - Vision Captures
    public func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCaptureRow? {
        let response = try await client
            .from("vision_captures")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: visionGroupId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .execute()
            
        let rows = try JSONDecoder.tv().decode([VisionCaptureRow].self, from: response.data)
        return rows.first
    }

    public func upsertVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCaptureRow {
        let payload = [
            "user_id": userId.uuidString.lowercased(),
            "vision_group_id": visionGroupId.uuidString.lowercased(),
            "day_key": dayKey
        ]
        let response = try await client
            .from("vision_captures")
            .upsert(payload, onConflict: "user_id,vision_group_id,day_key")
            .select()
            .single()
            .execute()
            
        return try JSONDecoder.tv().decode(VisionCaptureRow.self, from: response.data)
    }

    public func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCaptureRow] {
        guard !ids.isEmpty else { return [] }
        let response = try await client
            .from("vision_captures")
            .select()
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()
            
        return try JSONDecoder.tv().decode([VisionCaptureRow].self, from: response.data)
    }

    public func fetchVisionGroups(userId: UUID, orderDescending: Bool) async throws -> [DBVisionGroup] {
        let response = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: !orderDescending)
            .execute()
            
        return try JSONDecoder.tv().decode([DBVisionGroup].self, from: response.data)
    }

    public func fetchVisionGroups(userId: UUID) async throws -> [VisionGroupRow] {
        let res = try await client
            .from("vision_groups")
            .select("id,name,emoji,created_at")
            .eq("user_id", value: userId.uuidString.lowercased())
            .order("created_at", ascending: false)
            .execute()
        return try JSONDecoder.tv().decode([VisionGroupRow].self, from: res.data)
    }

}

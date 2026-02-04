import Supabase
import Foundation

public final class RemoteVisionRepository: VisionRepositoryProtocol {
    private let client: SupabaseClient

    private struct VisionGroupUpdatePayload: Encodable {
        let name: String
        let emoji: String?
        let colorHex: String?

        enum CodingKeys: String, CodingKey {
            case name = "name"
            case emoji = "emoji"
            case colorHex = "color_hex"
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(name, forKey: .name)
            if let emoji {
                try container.encode(emoji, forKey: .emoji)
            } else {
                try container.encodeNil(forKey: .emoji)
            }
            if let colorHex {
                try container.encode(colorHex, forKey: .colorHex)
            } else {
                try container.encodeNil(forKey: .colorHex)
            }
        }
    }
    
    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - Vision Groups

    public func fetchVisionGroup(id: UUID) async throws -> VisionGroup {
        do {
            let dto: PublicSchema.VisionGroupsSelect = try await client
                .from("vision_groups")
                .select()
                .eq("id", value: id)
                .single()
                .execute()
                .value

            return VisionGroupMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchVisionGroups(userId: UUID) async throws -> [VisionGroup] {
        do {
            let dtos: [PublicSchema.VisionGroupsSelect] = try await client
                .from("vision_groups")
                .select()
                .eq("user_id", value: userId)
                .order("created_at", ascending: false)
                .execute()
                .value

            return dtos.map(VisionGroupMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func createVisionGroup(_ group: VisionGroup) async throws -> VisionGroup {
        let insert = PublicSchema.VisionGroupsInsert(
            createdAt: nil,
            colorHex: group.colorHex,
            emoji: group.emoji,
            id: group.id,
            name: group.name,
            userId: group.userId
        )

        do {
            let dto: PublicSchema.VisionGroupsSelect = try await client
                .from("vision_groups")
                .insert(insert)
                .select()
                .single()
                .execute()
                .value

            return VisionGroupMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func updateVisionGroup(_ group: VisionGroup) async throws -> VisionGroup {
        let update = VisionGroupUpdatePayload(
            name: group.name,
            emoji: group.emoji,
            colorHex: group.colorHex
        )

        do {
            let dto: PublicSchema.VisionGroupsSelect = try await client
                .from("vision_groups")
                .update(update)
                .eq("id", value: group.id)
                .select()
                .single()
                .execute()
                .value

            return VisionGroupMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func deleteVisionGroup(id: UUID) async throws {
        do {
            try await client
                .from("vision_groups")
                .delete()
                .eq("id", value: id)
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    // MARK: - Vision Captures

    public func fetchVisionCapture(id: UUID) async throws -> VisionCapture {
        do {
            let dto: PublicSchema.VisionCapturesSelect = try await client
                .from("vision_captures")
                .select()
                .eq("id", value: id)
                .single()
                .execute()
                .value

            return VisionCaptureMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCapture? {
        do {
            let dtos: [PublicSchema.VisionCapturesSelect] = try await client
                .from("vision_captures")
                .select()
                .eq("user_id", value: userId)
                .eq("vision_group_id", value: visionGroupId)
                .eq("day_key", value: dayKey)
                .execute()
                .value

            return dtos.first.map(VisionCaptureMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCapture] {
        guard !ids.isEmpty else { return [] }
        do {
            let dtos: [PublicSchema.VisionCapturesSelect] = try await client
                .from("vision_captures")
                .select()
                .in("id", values: ids)
                .execute()
                .value

            return dtos.map(VisionCaptureMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func createVisionCapture(_ item: VisionCapture) async throws -> VisionCapture {
        let insert = PublicSchema.VisionCapturesInsert(
            createdAt: nil,
            dayKey: item.dayKey,
            id: item.id,
            userId: item.userId,
            visionGroupId: item.visionGroupId
        )

        do {
            let dto: PublicSchema.VisionCapturesSelect = try await client
                .from("vision_captures")
                .insert(insert)
                .select()
                .single()
                .execute()
                .value

            return VisionCaptureMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }
}

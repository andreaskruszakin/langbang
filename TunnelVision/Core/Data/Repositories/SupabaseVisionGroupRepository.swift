//
//  SupabaseVisionGroupRepository.swift
//  TunnelVision
//
//  Concrete implementation of VisionGroupRepositoryProtocol using Supabase.
//  Flow: Fetch DTO → Map to Domain → Return
//

import Foundation
import Supabase

final class SupabaseVisionGroupRepository: VisionGroupRepositoryProtocol {

    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - VisionGroupRepositoryProtocol

    func fetchVisionGroup(id: UUID) async throws -> VisionGroup {
        let dto: PublicSchema.VisionGroupsSelect = try await client
            .from("vision_groups")
            .select()
            .eq("id", value: id)
            .single()
            .execute()
            .value

        return VisionGroupMapper.toDomain(dto)
    }

    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroup] {
        let dtos: [PublicSchema.VisionGroupsSelect] = try await client
            .from("vision_groups")
            .select()
            .eq("user_id", value: userId)
            .order("created_at", ascending: false)
            .execute()
            .value

        return dtos.map(VisionGroupMapper.toDomain)
    }

    func createVisionGroup(_ group: VisionGroup) async throws -> VisionGroup {
        let insert = PublicSchema.VisionGroupsInsert(
            createdAt: nil,
            emoji: group.emoji,
            id: group.id,
            name: group.name,
            userId: group.userId
        )

        let dto: PublicSchema.VisionGroupsSelect = try await client
            .from("vision_groups")
            .insert(insert)
            .select()
            .single()
            .execute()
            .value

        return VisionGroupMapper.toDomain(dto)
    }

    func updateVisionGroup(_ group: VisionGroup) async throws -> VisionGroup {
        let update = PublicSchema.VisionGroupsUpdate(
            createdAt: nil,
            emoji: group.emoji,
            id: nil,
            name: group.name,
            userId: nil
        )

        let dto: PublicSchema.VisionGroupsSelect = try await client
            .from("vision_groups")
            .update(update)
            .eq("id", value: group.id)
            .select()
            .single()
            .execute()
            .value

        return VisionGroupMapper.toDomain(dto)
    }

    func deleteVisionGroup(id: UUID) async throws {
        try await client
            .from("vision_groups")
            .delete()
            .eq("id", value: id)
            .execute()
    }
}

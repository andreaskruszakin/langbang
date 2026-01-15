//
//  SupabaseFriendRepository.swift
//  TunnelVision
//
//  Concrete implementation of FriendRepositoryProtocol using Supabase.
//  Flow: Fetch DTO → Map to Domain → Return
//

import Foundation
import Supabase

final class SupabaseFriendRepository: FriendRepositoryProtocol {

    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - FriendRepositoryProtocol

    func fetchFriends(userId: UUID) async throws -> [Friend] {
        let dtos: [PublicSchema.FriendsSelect] = try await client
            .from("friends")
            .select()
            .eq("status", value: "accepted")
            .or("requester_id.eq.\(userId),addressee_id.eq.\(userId)")
            .execute()
            .value

        return dtos.map(FriendMapper.toDomain)
    }

    func fetchPendingRequests(userId: UUID) async throws -> [Friend] {
        let dtos: [PublicSchema.FriendsSelect] = try await client
            .from("friends")
            .select()
            .eq("status", value: "pending")
            .eq("addressee_id", value: userId)
            .execute()
            .value

        return dtos.map(FriendMapper.toDomain)
    }

    func fetchFriendship(userId: UUID, otherUserId: UUID) async throws -> Friend? {
        let dtos: [PublicSchema.FriendsSelect] = try await client
            .from("friends")
            .select()
            .or("and(requester_id.eq.\(userId),addressee_id.eq.\(otherUserId)),and(requester_id.eq.\(otherUserId),addressee_id.eq.\(userId))")
            .limit(1)
            .execute()
            .value

        return dtos.first.map(FriendMapper.toDomain)
    }

    func sendFriendRequest(from requesterId: UUID, to addresseeId: UUID) async throws -> Friend {
        let insert = PublicSchema.FriendsInsert(
            addresseeId: addresseeId,
            createdAt: nil,
            id: nil,
            requesterId: requesterId,
            status: .pending
        )

        let dto: PublicSchema.FriendsSelect = try await client
            .from("friends")
            .insert(insert)
            .select()
            .single()
            .execute()
            .value

        return FriendMapper.toDomain(dto)
    }

    func acceptFriendRequest(friendId: UUID) async throws -> Friend {
        let update = PublicSchema.FriendsUpdate(
            addresseeId: nil,
            createdAt: nil,
            id: nil,
            requesterId: nil,
            status: .accepted
        )

        let dto: PublicSchema.FriendsSelect = try await client
            .from("friends")
            .update(update)
            .eq("id", value: friendId)
            .select()
            .single()
            .execute()
            .value

        return FriendMapper.toDomain(dto)
    }

    func declineFriendRequest(friendId: UUID) async throws {
        try await client
            .from("friends")
            .delete()
            .eq("id", value: friendId)
            .execute()
    }

    func removeFriend(friendId: UUID) async throws {
        try await client
            .from("friends")
            .delete()
            .eq("id", value: friendId)
            .execute()
    }

    func blockUser(friendId: UUID) async throws {
        let update = PublicSchema.FriendsUpdate(
            addresseeId: nil,
            createdAt: nil,
            id: nil,
            requesterId: nil,
            status: .blocked
        )

        try await client
            .from("friends")
            .update(update)
            .eq("id", value: friendId)
            .execute()
    }
}

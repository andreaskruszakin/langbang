//
//  RemoteFriendRepository.swift
//  TunnelVision
//
//  Concrete implementation of FriendRepositoryProtocol using Supabase.
//  Flow: Fetch DTO → Map to Domain → Return
//

import Foundation
import Supabase

public final class RemoteFriendRepository: FriendRepositoryProtocol {

    private let client: SupabaseClient

    public init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - FriendRepositoryProtocol

    public func fetchFriends(userId: UUID) async throws -> [Friend] {
        do {
            let dtos: [PublicSchema.FriendsSelect] = try await client
                .from("friends")
                .select()
                .eq("status", value: "accepted")
                .or("requester_id.eq.\(userId),addressee_id.eq.\(userId)")
                .execute()
                .value

            return dtos.map(FriendMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchPendingRequests(userId: UUID) async throws -> [Friend] {
        do {
            let dtos: [PublicSchema.FriendsSelect] = try await client
                .from("friends")
                .select()
                .eq("status", value: "pending")
                .eq("addressee_id", value: userId)
                .execute()
                .value

            return dtos.map(FriendMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func fetchFriendship(userId: UUID, otherUserId: UUID) async throws -> Friend? {
        do {
            let dtos: [PublicSchema.FriendsSelect] = try await client
                .from("friends")
                .select()
                .or("and(requester_id.eq.\(userId),addressee_id.eq.\(otherUserId)),and(requester_id.eq.\(otherUserId),addressee_id.eq.\(userId))")
                .limit(1)
                .execute()
                .value

            return dtos.first.map(FriendMapper.toDomain)
        } catch {
            throw error.asDomainError
        }
    }

    public func sendFriendRequest(from requesterId: UUID, to addresseeId: UUID, referralCodeUsed: String?) async throws -> Friend {
        let insert = PublicSchema.FriendsInsert(
            addresseeId: addresseeId,
            createdAt: nil,
            id: nil,
            requesterId: requesterId,
            referralCodeUsed: referralCodeUsed,
            status: .pending
        )

        do {
            let dto: PublicSchema.FriendsSelect = try await client
                .from("friends")
                .insert(insert)
                .select()
                .single()
                .execute()
                .value

            return FriendMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func createFriendship(from requesterId: UUID, to addresseeId: UUID, status: FriendStatus) async throws -> Friend {
        let dbStatus = PublicSchema.FriendStatus(rawValue: status.rawValue) ?? .pending
        let insert = PublicSchema.FriendsInsert(
            addresseeId: addresseeId,
            createdAt: nil,
            id: nil,
            requesterId: requesterId,
            referralCodeUsed: nil,
            status: dbStatus
        )

        do {
            let dto: PublicSchema.FriendsSelect = try await client
                .from("friends")
                .insert(insert)
                .select()
                .single()
                .execute()
                .value

            return FriendMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func acceptFriendRequest(friendId: UUID) async throws -> Friend {
        let update = PublicSchema.FriendsUpdate(
            addresseeId: nil,
            createdAt: nil,
            id: nil,
            requesterId: nil,
            referralCodeUsed: nil,
            status: .accepted
        )

        do {
            let dto: PublicSchema.FriendsSelect = try await client
                .from("friends")
                .update(update)
                .eq("id", value: friendId)
                .select()
                .single()
                .execute()
                .value

            return FriendMapper.toDomain(dto)
        } catch {
            throw error.asDomainError
        }
    }

    public func declineFriendRequest(friendId: UUID) async throws {
        do {
            try await client
                .from("friends")
                .delete()
                .eq("id", value: friendId)
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func removeFriend(friendId: UUID) async throws {
        do {
            try await client
                .from("friends")
                .delete()
                .eq("id", value: friendId)
                .execute()
        } catch {
            throw error.asDomainError
        }
    }

    public func blockUser(friendId: UUID) async throws {
        let update = PublicSchema.FriendsUpdate(
            addresseeId: nil,
            createdAt: nil,
            id: nil,
            requesterId: nil,
            referralCodeUsed: nil,
            status: .blocked
        )

        do {
            try await client
                .from("friends")
                .update(update)
                .eq("id", value: friendId)
                .execute()
        } catch {
            throw error.asDomainError
        }
    }
}

//
//  SupabaseUserRepository.swift
//  TunnelVision
//
//  Concrete implementation of UserRepositoryProtocol using Supabase.
//  Flow: Fetch DTO → Map to Domain → Return
//

import Foundation
import Supabase

final class SupabaseUserRepository: UserRepositoryProtocol {

    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    // MARK: - UserRepositoryProtocol

    func fetchUser(id: UUID) async throws -> AppUser {
        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .select()
            .eq("id", value: id)
            .single()
            .execute()
            .value

        // Email comes from Auth, not user_profiles table
        let email = try? await client.auth.session.user.email
        return UserMapper.toDomain(dto, email: email ?? "")
    }

    func fetchCurrentUser() async throws -> AppUser? {
        guard let userId = try? await client.auth.session.user.id else {
            return nil
        }

        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .select()
            .eq("id", value: userId)
            .single()
            .execute()
            .value

        let email = try? await client.auth.session.user.email
        return UserMapper.toDomain(dto, email: email ?? "")
    }

    func updateUser(_ user: AppUser) async throws -> AppUser {
        let update = PublicSchema.UserProfilesUpdate(
            createdat: nil,
            displayname: user.displayName,
            id: nil,
            isPremium: user.isPremium,
            phonenumber: user.phoneNumber,
            profileImageUrl: nil,
            showHabitsOnPublicProfile: nil,
            stats: nil,
            username: user.username
        )

        let dto: PublicSchema.UserProfilesSelect = try await client
            .from("user_profiles")
            .update(update)
            .eq("id", value: user.id)
            .select()
            .single()
            .execute()
            .value

        return UserMapper.toDomain(dto, email: user.email)
    }

    func deleteUser(id: UUID) async throws {
        try await client
            .from("user_profiles")
            .delete()
            .eq("id", value: id)
            .execute()
    }
}

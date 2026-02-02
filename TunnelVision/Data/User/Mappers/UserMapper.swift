//
//  UserMapper.swift
//  TunnelVision
//
//  Translates PublicSchema.UserProfilesSelect → AppUser.
//  No business logic—faithful translation only.
//

import Foundation
import Supabase

enum UserMapper {
    /// Maps DTO to domain model.
    /// - Parameters:
    ///   - dto: The database row from user_profiles table
    ///   - email: Email from Auth.User (not stored in user_profiles)
    /// - Returns: Domain AppUser
    static func toDomain(_ dto: PublicSchema.UserProfilesSelect, email: String = "") -> AppUser {
        let createdAt = dto.createdat.iso8601ToDateOrNow()

        // Decode stats if present (AnyJSON can be encoded/decoded)
        let statsDTO: UserStatsDTO? = dto.stats.flatMap(AnyJSONMapper.map)
        let userStats = statsDTO?.toDomain() ?? UserStats()

        return AppUser(
            id: dto.id,
            username: dto.username,
            displayName: dto.displayname ?? dto.username,
            email: email,
            phoneNumber: dto.phonenumber,
            profileImageUrl: dto.profileImageUrl,
            createdAt: createdAt,
            updatedAt: createdAt, // user_profiles has no updated_at column
            isPremium: dto.isPremium ?? false,
            showHabitsOnPublicProfile: dto.showHabitsOnPublicProfile ?? true,
            stats: userStats
        )
    }

    static func mapStats(_ stats: UserStats) -> AnyJSON? {
        let dto = UserStatsDTO(from: stats)
        return try? AnyJSON(dto)
    }
}

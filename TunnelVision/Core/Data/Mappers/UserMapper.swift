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
    // Uses centralized AppDateFormatters from Core/Utils/DateFormatters.swift

    /// Maps DTO to domain model.
    /// - Parameters:
    ///   - dto: The database row from user_profiles table
    ///   - email: Email from Auth.User (not stored in user_profiles)
    /// - Returns: Domain AppUser
    static func toDomain(_ dto: PublicSchema.UserProfilesSelect, email: String = "") -> AppUser {
        let createdAt = dto.createdat.iso8601ToDate() ?? Date()

        // Decode stats if present (AnyJSON can be encoded/decoded)
        let userStats: UserStats
        if let statsJson = dto.stats {
            do {
                let statsData = try JSONEncoder().encode(statsJson)
                userStats = try JSONDecoder().decode(UserStats.self, from: statsData)
            } catch {
                #if DEBUG
                print("⚠️ [UserMapper] Failed to decode user stats: \(error)")
                #endif
                userStats = UserStats()
            }
        } else {
            userStats = UserStats()
        }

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
        guard let data = try? JSONEncoder().encode(stats),
              let json = try? JSONDecoder().decode(AnyJSON.self, from: data) else {
            return nil
        }
        return json
    }
}

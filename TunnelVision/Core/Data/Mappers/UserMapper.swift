//
//  UserMapper.swift
//  TunnelVision
//
//  Translates PublicSchema.UserProfilesSelect → AppUser.
//  No business logic—faithful translation only.
//

import Foundation

enum UserMapper {

    // Static formatter for performance (never instantiate in loops)
    private static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    // Fallback formatter without fractional seconds
    private static let iso8601FallbackFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    /// Maps DTO to domain model.
    /// - Parameters:
    ///   - dto: The database row from user_profiles table
    ///   - email: Email from Auth.User (not stored in user_profiles)
    /// - Returns: Domain AppUser
    static func toDomain(_ dto: PublicSchema.UserProfilesSelect, email: String = "") -> AppUser {
        let createdAt = parseDate(dto.createdat)

        return AppUser(
            id: dto.id,
            username: dto.username,
            displayName: dto.displayname ?? dto.username,
            email: email,
            phoneNumber: dto.phonenumber,
            createdAt: createdAt,
            updatedAt: createdAt, // user_profiles has no updated_at column
            isPremium: dto.isPremium ?? false
        )
    }

    // MARK: - Private Helpers

    private static func parseDate(_ dateString: String) -> Date {
        if let date = iso8601Formatter.date(from: dateString) {
            return date
        }
        if let date = iso8601FallbackFormatter.date(from: dateString) {
            return date
        }
        return Date()
    }
}

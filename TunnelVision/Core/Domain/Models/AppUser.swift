//
//  AppUser.swift
//  TunnelVision
//
//  Domain model representing a user profile in the app.
//  Maps from PublicSchema.UserProfilesSelect via UserMapper.
//  Named AppUser to avoid collision with Auth.User from Supabase SDK.
//

import Foundation

public struct AppUser: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let username: String
    public let displayName: String
    public let email: String
    public let phoneNumber: String?
    public let profileImageUrl: String?
    public let createdAt: Date
    public let updatedAt: Date
    public var isPremium: Bool
    public var showHabitsOnPublicProfile: Bool
    public var stats: UserStats

    public init(
        id: UUID,
        username: String,
        displayName: String,
        email: String,
        phoneNumber: String?,
        profileImageUrl: String?,
        createdAt: Date,
        updatedAt: Date,
        isPremium: Bool,
        showHabitsOnPublicProfile: Bool,
        stats: UserStats
    ) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.email = email
        self.phoneNumber = phoneNumber
        self.profileImageUrl = profileImageUrl
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isPremium = isPremium
        self.showHabitsOnPublicProfile = showHabitsOnPublicProfile
        self.stats = stats
    }
}

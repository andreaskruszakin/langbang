//
//  AppUser.swift
//  TunnelVision
//
//  Domain model representing a user profile in the app.
//  Maps from PublicSchema.UserProfilesSelect via UserMapper.
//  Named AppUser to avoid collision with Auth.User from Supabase SDK.
//

import Foundation

struct AppUser: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let username: String
    let displayName: String
    let email: String
    let phoneNumber: String?
    let createdAt: Date
    let updatedAt: Date
    var isPremium: Bool = false
}

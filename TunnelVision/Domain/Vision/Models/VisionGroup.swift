//
//  VisionGroup.swift
//  TunnelVision
//
//  Domain model representing a vision group (category of habits).
//  Maps from PublicSchema.VisionGroupsSelect via VisionGroupMapper.
//

import Foundation

public struct VisionGroup: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let userId: UUID
    public let name: String
    public let emoji: String?
    public let colorHex: String?
    public let createdAt: Date
    
    public init(
        id: UUID,
        userId: UUID,
        name: String,
        emoji: String?,
        colorHex: String?,
        createdAt: Date
    ) {
        self.id = id
        self.userId = userId
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
        self.createdAt = createdAt
    }
}

// MARK: - Convenience Initializers

extension VisionGroup {
    /// Creates a lightweight VisionGroup for UI state (selection, etc.)
    /// When userId is unknown (e.g., pre-save), uses a placeholder UUID.
    public init(id: UUID, name: String, emoji: String?, colorHex: String? = nil) {
        self.init(
            id: id,
            userId: UUID(), // Placeholder for UI-only usage
            name: name,
            emoji: emoji,
            colorHex: colorHex,
            createdAt: Date.now
        )
    }
}

//
//  VisionGroup.swift
//  TunnelVision
//
//  Domain model representing a vision group (category of habits).
//  Maps from PublicSchema.VisionGroupsSelect via VisionGroupMapper.
//

import Foundation

struct VisionGroup: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let userId: UUID
    let name: String
    let emoji: String?
    let createdAt: Date
}

// MARK: - Legacy Convenience Initializers

extension VisionGroup {
    /// Creates a VisionGroup from the legacy DB model.
    /// Used during migration; prefer VisionGroupMapper.toDomain(_:) for new code.
    init(dbModel: DBVisionGroup) {
        self.init(
            id: dbModel.id,
            userId: dbModel.user_id,
            name: dbModel.name,
            emoji: dbModel.emoji,
            createdAt: dbModel.created_at
        )
    }

    /// Creates a lightweight VisionGroup for UI state (selection, etc.)
    /// When userId is unknown (e.g., pre-save), uses a placeholder UUID.
    init(id: UUID, name: String, emoji: String?) {
        self.init(
            id: id,
            userId: UUID(), // Placeholder for UI-only usage
            name: name,
            emoji: emoji,
            createdAt: Date()
        )
    }
}

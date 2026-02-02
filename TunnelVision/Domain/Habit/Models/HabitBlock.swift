//
//  HabitBlock.swift
//  TunnelVision
//
//  Domain model representing a habit block configuration.
//

import Foundation

public struct HabitBlock: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let habitId: UUID
    public let itemType: String
    public let identifiers: [String]
    public let active: Bool

    public init(id: UUID = UUID(), habitId: UUID, itemType: String, identifiers: [String], active: Bool) {
        self.id = id
        self.habitId = habitId
        self.itemType = itemType
        self.identifiers = identifiers
        self.active = active
    }
}

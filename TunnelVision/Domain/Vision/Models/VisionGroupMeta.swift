import Foundation

public struct VisionGroupMeta: Sendable, Equatable {
    public let id: UUID
    public let name: String?
    public let emoji: String?
    public let colorHex: String?
    
    public init(id: UUID, name: String?, emoji: String?, colorHex: String?) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
    }
}

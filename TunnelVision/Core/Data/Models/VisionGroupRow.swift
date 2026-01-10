import Foundation

public struct VisionGroupRow: Codable, Identifiable {
    public let id: UUID
    public let name: String?
    public let emoji: String?
    public let created_at: Date
    
    public init(id: UUID, name: String?, emoji: String?, created_at: Date) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.created_at = created_at
    }
}

import Foundation

public struct VisionGroupMetaRow: Codable {
    public let id: UUID
    public let name: String?
    public let emoji: String?
    
    public init(id: UUID, name: String?, emoji: String?) {
        self.id = id
        self.name = name
        self.emoji = emoji
    }
}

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

// public struct VisionGroupRow: Codable {
//     public let id: UUID
//     public let user_id: UUID
//     public let name: String
//     public let emoji: String?
    
//     public init(id: UUID, user_id: UUID, name: String, emoji: String?) {
//         self.id = id
//         self.user_id = user_id
//         self.name = name
//         self.emoji = emoji
//     }
// }
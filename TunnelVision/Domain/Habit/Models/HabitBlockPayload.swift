import Foundation

/// Type of blocked item (app or category)
public enum BlockItemType: String, Sendable {
    case app
    case category
}

/// Payload for storing/retrieving habit-level app blocks
public struct HabitBlockPayload: Equatable, Sendable {
    public let habitId: UUID
    public let itemType: BlockItemType
    /// Base64-encoded app/category tokens
    public let identifiers: [String]
    
    public init(habitId: UUID, itemType: BlockItemType, identifiers: [String]) {
        self.habitId = habitId
        self.itemType = itemType
        self.identifiers = identifiers
    }
    
    /// Decodes the identifiers back to raw Data
    public var tokenData: [Data] {
        identifiers.compactMap { Data(base64Encoded: $0) }
    }
}

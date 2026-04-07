import Foundation

/// A unified model representing an active focus intent (Timer or Schedule).
/// This is a pure domain model used by the FocusEngine to manage state.
public struct FocusSession: Equatable, Identifiable, Sendable, Codable {
    public enum SessionType: String, Sendable, Codable {
        case timer
        case schedule
        case limit
        case limitSchedule
        case limitThreshold
        /// A temporary exemption that lifts shields for specific tokens until expiry.
        case exemption
    }

    /// The unique identifier (usually the Habit ID)
    public let id: UUID
    
    /// Display name of the habit
    public let name: String
    
    /// Display emoji for the habit
    public let emoji: String
    
    /// The type of session
    public let type: SessionType
    
    /// Optional expiration date (for timers)
    public let expiry: Date?
    
    /// Optional vision group identifier
    public let visionGroupId: UUID?

    /// Raw data arrays for tokens.
    /// Each Data item is an encoded ApplicationToken or ActivityCategoryToken.
    public let appTokens: [Data]
    public let categoryTokens: [Data]
    
    public init(
        id: UUID,
        name: String,
        emoji: String,
        type: SessionType,
        expiry: Date? = nil,
        visionGroupId: UUID? = nil,
        appTokens: [Data] = [],
        categoryTokens: [Data] = []
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.type = type
        self.expiry = expiry
        self.visionGroupId = visionGroupId
        self.appTokens = appTokens
        self.categoryTokens = categoryTokens
    }
}

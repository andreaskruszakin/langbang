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
    /// Each Data item is an encoded ApplicationToken, ActivityCategoryToken, or WebDomainToken.
    public let appTokens: [Data]
    public let categoryTokens: [Data]
    public let webDomainTokens: [Data]

    public init(
        id: UUID,
        name: String,
        emoji: String,
        type: SessionType,
        expiry: Date? = nil,
        visionGroupId: UUID? = nil,
        appTokens: [Data] = [],
        categoryTokens: [Data] = [],
        webDomainTokens: [Data] = []
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.type = type
        self.expiry = expiry
        self.visionGroupId = visionGroupId
        self.appTokens = appTokens
        self.categoryTokens = categoryTokens
        self.webDomainTokens = webDomainTokens
    }

    // Decode webDomainTokens as optional so existing on-disk FocusSession data (persisted before
    // web domains were supported) still loads without blowing up.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        emoji = try c.decode(String.self, forKey: .emoji)
        type = try c.decode(SessionType.self, forKey: .type)
        expiry = try c.decodeIfPresent(Date.self, forKey: .expiry)
        visionGroupId = try c.decodeIfPresent(UUID.self, forKey: .visionGroupId)
        appTokens = try c.decodeIfPresent([Data].self, forKey: .appTokens) ?? []
        categoryTokens = try c.decodeIfPresent([Data].self, forKey: .categoryTokens) ?? []
        webDomainTokens = try c.decodeIfPresent([Data].self, forKey: .webDomainTokens) ?? []
    }
}

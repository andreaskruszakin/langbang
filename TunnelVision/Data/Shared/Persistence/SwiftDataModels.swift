import Foundation
import SwiftData

// MARK: - SwiftData Models (Data Layer)
// These models are used for high-performance reading in the Presentation layer via @Query.
// They are mapped to Domain Models for business logic and writing.

@Model
public final class HabitEntity {
    @Attribute(.unique) public var id: UUID
    public var userId: UUID
    public var title: String
    public var emoji: String
    public var habitType: String
    public var recurrenceFrequency: String
    public var recurrenceDaysJSON: String
    public var payloadJSON: Data?
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?
    public var isSoftDeleted: Bool

    public init(
        id: UUID,
        userId: UUID,
        title: String,
        emoji: String,
        habitType: String,
        recurrenceFrequency: String,
        recurrenceDaysJSON: String,
        payloadJSON: Data? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isSoftDeleted: Bool = false
    ) {
        self.id = id
        self.userId = userId
        self.title = title
        self.emoji = emoji
        self.habitType = habitType
        self.recurrenceFrequency = recurrenceFrequency
        self.recurrenceDaysJSON = recurrenceDaysJSON
        self.payloadJSON = payloadJSON
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isSoftDeleted = isSoftDeleted
    }
}

@Model
public final class OccurrenceEntity {
    @Attribute(.unique) public var id: UUID
    public var habitId: UUID
    public var dayKey: String
    public var startAt: Date?
    public var endAt: Date?
    public var updatedAt: Date
    public var isSoftDeleted: Bool

    public init(
        id: UUID,
        habitId: UUID,
        dayKey: String,
        startAt: Date? = nil,
        endAt: Date? = nil,
        updatedAt: Date = Date(),
        isSoftDeleted: Bool = false
    ) {
        self.id = id
        self.habitId = habitId
        self.dayKey = dayKey
        self.startAt = startAt
        self.endAt = endAt
        self.updatedAt = updatedAt
        self.isSoftDeleted = isSoftDeleted
    }
}

@Model
public final class ProgressEntity {
    @Attribute(.unique) public var id: UUID
    public var occurrenceId: UUID
    public var completed: Bool
    public var completedAt: Date?
    public var value: Double
    public var unit: String
    public var isSkipped: Bool
    public var updatedAt: Date

    public init(
        id: UUID,
        occurrenceId: UUID,
        completed: Bool,
        completedAt: Date? = nil,
        value: Double,
        unit: String,
        isSkipped: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.occurrenceId = occurrenceId
        self.completed = completed
        self.completedAt = completedAt
        self.value = value
        self.unit = unit
        self.isSkipped = isSkipped
        self.updatedAt = updatedAt
    }
}

@Model
public final class ProfileEntity {
    @Attribute(.unique) public var id: UUID
    public var username: String
    public var displayName: String?
    public var email: String?
    public var profileImageUrl: String?
    public var isPremium: Bool
    public var payloadJSON: Data?
    public var updatedAt: Date

    public init(
        id: UUID,
        username: String,
        displayName: String? = nil,
        email: String? = nil,
        profileImageUrl: String? = nil,
        isPremium: Bool = false,
        payloadJSON: Data? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.email = email
        self.profileImageUrl = profileImageUrl
        self.isPremium = isPremium
        self.payloadJSON = payloadJSON
        self.updatedAt = updatedAt
    }
}

@Model
public final class VisionEntity {
    @Attribute(.unique) public var id: UUID
    public var userId: UUID
    public var name: String
    public var emoji: String?
    public var createdAt: Date

    public init(
        id: UUID,
        userId: UUID,
        name: String,
        emoji: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.name = name
        self.emoji = emoji
        self.createdAt = createdAt
    }
}

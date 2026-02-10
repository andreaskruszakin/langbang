import Foundation

public enum HabitReflectionMessageRole: String, Codable, Sendable, Equatable {
    case user
    case coach
}

public struct HabitReflectionMessagePayload: Sendable, Equatable {
    public let role: HabitReflectionMessageRole
    public let text: String

    public init(role: HabitReflectionMessageRole, text: String) {
        self.role = role
        self.text = text
    }
}

public struct HabitReflectionCreateRequest: Sendable, Equatable {
    public let habitId: UUID
    public let userId: UUID
    public let question: String
    public let headline: String
    public let note: String
    public let messages: [HabitReflectionMessagePayload]

    public init(
        habitId: UUID,
        userId: UUID,
        question: String,
        headline: String,
        note: String,
        messages: [HabitReflectionMessagePayload]
    ) {
        self.habitId = habitId
        self.userId = userId
        self.question = question
        self.headline = headline
        self.note = note
        self.messages = messages
    }
}

public struct HabitReflectionSummary: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let habitId: UUID
    public let userId: UUID
    public let question: String
    public let headline: String
    public let note: String
    public let createdAt: Date
    public let updatedAt: Date
    public let messageCount: Int

    public init(
        id: UUID,
        habitId: UUID,
        userId: UUID,
        question: String,
        headline: String,
        note: String,
        createdAt: Date,
        updatedAt: Date,
        messageCount: Int
    ) {
        self.id = id
        self.habitId = habitId
        self.userId = userId
        self.question = question
        self.headline = headline
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.messageCount = messageCount
    }
}

public struct HabitReflectionMessage: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let reflectionId: UUID
    public let role: HabitReflectionMessageRole
    public let text: String
    public let orderIndex: Int
    public let createdAt: Date

    public init(
        id: UUID,
        reflectionId: UUID,
        role: HabitReflectionMessageRole,
        text: String,
        orderIndex: Int,
        createdAt: Date
    ) {
        self.id = id
        self.reflectionId = reflectionId
        self.role = role
        self.text = text
        self.orderIndex = orderIndex
        self.createdAt = createdAt
    }
}

public struct HabitReflectionDetail: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let habitId: UUID
    public let userId: UUID
    public let question: String
    public let headline: String
    public let note: String
    public let createdAt: Date
    public let updatedAt: Date
    public let messages: [HabitReflectionMessage]

    public init(
        id: UUID,
        habitId: UUID,
        userId: UUID,
        question: String,
        headline: String,
        note: String,
        createdAt: Date,
        updatedAt: Date,
        messages: [HabitReflectionMessage]
    ) {
        self.id = id
        self.habitId = habitId
        self.userId = userId
        self.question = question
        self.headline = headline
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.messages = messages
    }
}

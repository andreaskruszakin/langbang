import Foundation

public struct VisionCapture: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let userId: UUID
    public let visionGroupId: UUID
    public let dayKey: String
    public let createdAt: Date

    public init(id: UUID, userId: UUID, visionGroupId: UUID, dayKey: String, createdAt: Date) {
        self.id = id
        self.userId = userId
        self.visionGroupId = visionGroupId
        self.dayKey = dayKey
        self.createdAt = createdAt
    }
}

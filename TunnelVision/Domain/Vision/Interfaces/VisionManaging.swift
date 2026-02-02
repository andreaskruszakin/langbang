import Foundation

public protocol VisionManaging: Sendable {
    func deleteVision(id: UUID) async throws
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID
}

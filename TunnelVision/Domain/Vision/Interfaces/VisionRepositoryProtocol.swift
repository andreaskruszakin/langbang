import Foundation

public protocol VisionRepositoryProtocol: Sendable {
    // MARK: - Vision Groups
    func fetchVisionGroup(id: UUID) async throws -> VisionGroup
    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroup]
    func createVisionGroup(_ group: VisionGroup) async throws -> VisionGroup
    func updateVisionGroup(_ group: VisionGroup) async throws -> VisionGroup
    func deleteVisionGroup(id: UUID) async throws

    // MARK: - Vision Captures
    func fetchVisionCapture(id: UUID) async throws -> VisionCapture
    func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCapture?
    func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCapture]
    func createVisionCapture(_ item: VisionCapture) async throws -> VisionCapture
}
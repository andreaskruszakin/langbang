import Foundation

public protocol VisionRepositoryProtocol {


    func fetchVisionGroupMeta(id: UUID) async throws -> VisionGroupMetaRow?

    func fetchVisionGroupMetas(userId: UUID) async throws -> [VisionGroupMetaRow]

    func fetchVisionGroupsByHabits(habits: [HabitHeaderRow]) async throws -> [VisionGroupMetaRow]

    func countVisions(userId: UUID) async throws -> Int

    func upsertVisionGroup(id: UUID?, userId: UUID, name: String, emoji: String) async throws -> UUID

    func replaceVisionGroupBlocks(visionGroupId: UUID, blocks: [(itemType: String, identifiers: [String])]) async throws

    func fetchVisionGroupBlocks(visionGroupId: UUID) async throws -> [VisionGroupBlockRow]
        
    func fetchVisionGroups(userId: UUID, limit: Int) async throws -> [DBVisionGroup]
    func fetchVisionGroups(userId: UUID, nameILike: String, limit: Int) async throws -> [DBVisionGroup]
    func fetchVisionGroups(userId: UUID, excludingId: UUID, limit: Int) async throws -> [DBVisionGroup]
    func fetchVisionGroups(userId: UUID, orderDescending: Bool) async throws -> [DBVisionGroup]

    func insertVisionGroup(userId: UUID, name: String, emoji: String?) async throws -> DBVisionGroup

    func updateVisionGroup(id: UUID, name: String, emoji: String?) async throws -> DBVisionGroup

    func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCaptureRow?
    func upsertVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCaptureRow
    func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCaptureRow]

    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroupRow]
    func deleteVisionGroup(id: UUID) async throws
    
    
}

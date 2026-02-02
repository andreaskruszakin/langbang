import Foundation

final class SyncingVisionRepository: VisionRepositoryProtocol {
    private let local: LocalVisionRepository
    private let remote: VisionRepositoryProtocol
    private let syncTracker: SyncTracker

    init(local: LocalVisionRepository, remote: VisionRepositoryProtocol, syncTracker: SyncTracker) {
        self.local = local
        self.remote = remote
        self.syncTracker = syncTracker
    }

    func fetchVisionGroup(id: UUID) async throws -> VisionGroup {
        if let cached = await local.fetchVisionGroup(id: id) {
            return cached
        }
        let group = try await remote.fetchVisionGroup(id: id)
        await local.upsertVisionGroups([group])
        return group
    }

    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroup] {
        let cached = await local.fetchVisionGroups(userId: userId)
        let syncKey = "visions_list_\(userId.uuidString.lowercased())"
        
        if !cached.isEmpty {
            if await syncTracker.startSync(key: syncKey) {
                Task {
                    do {
                        let fresh = try await remote.fetchVisionGroups(userId: userId)
                        await local.upsertVisionGroups(fresh)
                        await syncTracker.endSync(key: syncKey, success: true)
                    } catch {
                        await syncTracker.endSync(key: syncKey, success: false)
                    }
                }
            }
            return cached
        }
        
        let groups = try await remote.fetchVisionGroups(userId: userId)
        await local.upsertVisionGroups(groups)
        await syncTracker.endSync(key: syncKey, success: true)
        return groups
    }

    func createVisionGroup(_ group: VisionGroup) async throws -> VisionGroup {
        let created = try await remote.createVisionGroup(group)
        await local.upsertVisionGroups([created])
        return created
    }

    func updateVisionGroup(_ group: VisionGroup) async throws -> VisionGroup {
        let updated = try await remote.updateVisionGroup(group)
        await local.upsertVisionGroups([updated])
        return updated
    }

    func deleteVisionGroup(id: UUID) async throws {
        try await remote.deleteVisionGroup(id: id)
        await local.deleteVisionGroup(id: id)
    }

    func fetchVisionCapture(id: UUID) async throws -> VisionCapture {
        try await remote.fetchVisionCapture(id: id)
    }

    func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCapture? {
        try await remote.fetchVisionCapture(userId: userId, visionGroupId: visionGroupId, dayKey: dayKey)
    }

    func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCapture] {
        try await remote.fetchVisionCaptures(ids: ids)
    }

    func createVisionCapture(_ item: VisionCapture) async throws -> VisionCapture {
        try await remote.createVisionCapture(item)
    }
}

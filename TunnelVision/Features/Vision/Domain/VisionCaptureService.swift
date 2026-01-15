import Foundation

@MainActor
final class VisionCaptureService {
    private let visionRepository: VisionRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        visionRepository: VisionRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil
    ) {
        let supabase = SupabaseManager.shared
        
        if let visionRepository {
            self.visionRepository = visionRepository
        } else {
            self.visionRepository = supabase.repositoryRegistry.visionRepository
        }
        
        if let sessionProvider {
            self.sessionProvider = sessionProvider
        } else {
            self.sessionProvider = supabase.authStore
        }
    }

    // MARK: - Public API

    /// Ensures there is a capture row for the given combination.
    /// If it already exists, returns it; otherwise creates it.
    func ensureCapture(
        userId: UUID,
        visionGroupId: UUID,
        dayKey: String
    ) async throws -> VisionCaptureModel {
        if let existingRow = try await self.visionRepository.fetchVisionCapture(
            userId: userId,
            visionGroupId: visionGroupId,
            dayKey: dayKey
        ) {
#if DEBUG
            print("[VisionCaptureService] reusing capture \(existingRow.id) for user=\(userId) visionGroup=\(visionGroupId) day=\(dayKey)")
#endif
            return existingRow.asModel
        }

        let newRow = try await self.visionRepository.upsertVisionCapture(
            userId: userId,
            visionGroupId: visionGroupId,
            dayKey: dayKey
        )

#if DEBUG
        print("[VisionCaptureService] upserted capture \(newRow.id) user=\(userId) visionGroup=\(visionGroupId) day=\(dayKey)")
#endif
        return newRow.asModel
    }

    /// Convenience wrapper using the current authenticated user.
    func ensureCaptureForCurrentUser(
        visionGroupId: UUID,
        dayKey: String
    ) async throws -> VisionCaptureModel {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await ensureCapture(userId: uid, visionGroupId: visionGroupId, dayKey: dayKey)
    }

    /// Fetches existing captures for a set of ids and returns them as a dictionary.
    func fetchCapturesByIds(_ ids: [UUID]) async throws -> [UUID: VisionCaptureModel] {
        guard !ids.isEmpty else { return [:] }
        let rows = try await self.visionRepository.fetchVisionCaptures(ids: ids)
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.asModel) })
    }
}

private extension VisionCaptureRow {
    var asModel: VisionCaptureModel {
        VisionCaptureModel(
            id: id,
            user_id: user_id,
            vision_group_id: vision_group_id,
            day_key: day_key,
            created_at: created_at
        )
    }
}





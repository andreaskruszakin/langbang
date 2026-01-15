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
    ) async throws -> VisionCapture {
        if let existing = try await self.visionRepository.fetchVisionCapture(
            userId: userId,
            visionGroupId: visionGroupId,
            dayKey: dayKey
        ) {
#if DEBUG
            print("[VisionCaptureService] reusing capture \(existing.id) for user=\(userId) visionGroup=\(visionGroupId) day=\(dayKey)")
#endif
            return existing
        }

        let newCapture = VisionCapture(
            id: UUID(),
            userId: userId,
            visionGroupId: visionGroupId,
            dayKey: dayKey,
            createdAt: Date()
        )

        let created = try await self.visionRepository.createVisionCapture(newCapture)

#if DEBUG
        print("[VisionCaptureService] created capture \(created.id) user=\(userId) visionGroup=\(visionGroupId) day=\(dayKey)")
#endif
        return created
    }

    /// Convenience wrapper using the current authenticated user.
    func ensureCaptureForCurrentUser(
        visionGroupId: UUID,
        dayKey: String
    ) async throws -> VisionCapture {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await ensureCapture(userId: uid, visionGroupId: visionGroupId, dayKey: dayKey)
    }

}
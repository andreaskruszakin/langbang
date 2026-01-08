import Foundation
import Supabase

/// Service responsible for managing `vision_captures` records.
/// Provides idempotent creation and lookup helpers so the rest of the app
/// can treat captures as the single source of truth for daily vision activity.
final class VisionCaptureService {
    private let client: SupabaseClient
    private let getCurrentUser: () -> UUID?

    init(client: SupabaseClient, getCurrentUser: @escaping () -> UUID?) {
        self.client = client
        self.getCurrentUser = getCurrentUser
    }

    // MARK: - Public API

    /// Ensures there is a capture row for the given combination.
    /// If it already exists, returns it; otherwise creates it.
    func ensureCapture(
        userId: UUID,
        visionGroupId: UUID,
        dayKey: String
    ) async throws -> VisionCaptureModel {
        if let existing = try await fetchCapture(userId: userId, visionGroupId: visionGroupId, dayKey: dayKey) {
#if DEBUG
            print("[VisionCaptureService] reusing capture \(existing.id) for user=\(userId) visionGroup=\(visionGroupId) day=\(dayKey)")
#endif
            return existing
        }

        struct InsertPayload: Encodable {
            let user_id: String
            let vision_group_id: String
            let day_key: String
        }

        let payload = InsertPayload(
            user_id: userId.uuidString.lowercased(),
            vision_group_id: visionGroupId.uuidString.lowercased(),
            day_key: dayKey
        )

        let response = try await client
            .from("vision_captures")
            .upsert(payload, onConflict: "user_id,vision_group_id,day_key")
            .select("id,user_id,vision_group_id,day_key,created_at")
            .single()
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        let capture = try decoder.decode(VisionCaptureModel.self, from: response.data)
#if DEBUG
        print("[VisionCaptureService] upserted capture \(capture.id) user=\(userId) visionGroup=\(visionGroupId) day=\(dayKey)")
#endif
        return capture
    }

    /// Convenience wrapper using the current authenticated user.
    func ensureCaptureForCurrentUser(
        visionGroupId: UUID,
        dayKey: String
    ) async throws -> VisionCaptureModel {
        guard let uid = getCurrentUser() else { throw ServiceError.notAuthenticated }
        return try await ensureCapture(userId: uid, visionGroupId: visionGroupId, dayKey: dayKey)
    }

    /// Fetches existing captures for a set of ids and returns them as a dictionary.
    func fetchCapturesByIds(_ ids: [UUID]) async throws -> [UUID: VisionCaptureModel] {
        guard !ids.isEmpty else { return [:] }
        let response = try await client
            .from("vision_captures")
            .select("id,user_id,vision_group_id,day_key,created_at")
            .in("id", values: ids.map { $0.uuidString.lowercased() })
            .execute()

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        let rows = try decoder.decode([VisionCaptureModel].self, from: response.data)
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
    }

    // MARK: - Private helpers

    private func fetchCapture(
        userId: UUID,
        visionGroupId: UUID,
        dayKey: String
    ) async throws -> VisionCaptureModel? {
        let response = try await client
            .from("vision_captures")
            .select("id,user_id,vision_group_id,day_key,created_at")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("vision_group_id", value: visionGroupId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()

        guard !response.data.isEmpty else { return nil }

        let decoder = JSONDecoder.tv()
        decoder.dateDecodingStrategy = .tv_iso8601Compatible
        let rows = try decoder.decode([VisionCaptureModel].self, from: response.data)
        return rows.first
    }
}



import Foundation
import Supabase

@MainActor
final class BoostsService {
    private let habitRepository: HabitRepositoryProtocol
    private let socialRepository: SocialRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        habitRepository: HabitRepositoryProtocol? = nil,
        socialRepository: SocialRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil
    ) {
        let supabase = SupabaseManager.shared
        
        if let habitRepository {
            self.habitRepository = habitRepository
        } else {
            self.habitRepository = supabase.repositoryRegistry.habitRepository
        }
        
        if let socialRepository {
            self.socialRepository = socialRepository
        } else {
            self.socialRepository = supabase.repositoryRegistry.socialRepository
        }
        
        if let sessionProvider {
            self.sessionProvider = sessionProvider
        } else {
            self.sessionProvider = supabase.authStore
        }
    }

    /// Records a boost event for a vision group and returns the total number of
    /// unique boosters for the target user on the current day.
    ///
    /// The notification pipeline is fully handled on the backend:
    /// - `public.tap_boost(vision_uuid, target_user_uuid, booster_uuid)` inserts
    ///   into `public.boosts` with `ON CONFLICT` safeguards.
    /// - The `notify_boost_insert` trigger on `public.boosts` calls the
    ///   `/sendBoostNotification` Edge Function with the new `boost_id`.
    /// - The Edge Function builds the final push text
    ///   ("David and 2 others boosted ‘…’") and delivers it via Messaging.
    ///
    /// This client simply invokes `tap_boost` and then reads the current
    /// unique booster count so the UI can reflect how many friends have boosted.
    func tapBoost(
        visionGroupId: UUID,
        targetUserId: UUID,
        visionName: String,
        boosterDisplayName: String,
        fallbackHabitId: UUID,
        visionCaptureId: UUID? = nil
    ) async throws -> Int {
        guard let boosterId = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let dayKey = Date().tv_dayKey()
        let habitIds = try await fetchHabitIds(
            visionGroupId: visionGroupId,
            targetUserId: targetUserId,
            fallbackHabitId: fallbackHabitId
        )
        let canonicalHabitId = habitIds.first ?? fallbackHabitId

        try await socialRepository.tapBoost(
            visionId: canonicalHabitId,
            targetUserId: targetUserId,
            boosterId: boosterId
        )

        // After the tap (which may be a no-op if a row already exists for this
        // (vision,user,booster,day) tuple), compute the number of distinct
        // boosters so the client can render an accurate count.
        let total = try await fetchUniqueBoostCount(
            habitIds: habitIds,
            targetUserId: targetUserId,
            dayKey: dayKey
        )
        return total
    }

    /// Returns whether the target user has any incomplete habits for the given vision today.
    func hasIncompleteHabits(visionId: UUID, targetUserId: UUID, date: Date = Date()) async throws -> Bool {
        try await self.habitRepository.hasIncompleteHabits(visionId: visionId, targetUserId: targetUserId)
    }
}

private extension BoostsService {
    func fetchHabitIds(visionGroupId: UUID, targetUserId: UUID, fallbackHabitId: UUID) async throws -> [UUID] {
        let rows = try await self.habitRepository.fetchHabitsPartial(targetUserId: targetUserId)
        let matches = rows.filter { ($0.vision_group_id ?? $0.id) == visionGroupId }
        if matches.isEmpty {
            if let fallback = rows.first(where: { $0.id == fallbackHabitId }) {
                return [fallback.id]
            }
            return [fallbackHabitId]
        }
        return matches.map(\.id)
    }

    func fetchUniqueBoostCount(habitIds: [UUID], targetUserId: UUID, dayKey: String) async throws -> Int {
        guard !habitIds.isEmpty else { return 0 }
        let rows = try await self.socialRepository.fetchBoosts(
            targetUserId: targetUserId,
            dayKey: dayKey,
            habitIds: habitIds
        )
        return Set(rows.map(\.booster_id)).count
    }

    // Note: there is intentionally no client-side push RPC here. New rows in
    // `public.boosts` are observed by the `notify_boost_insert` trigger, which
    // calls the `sendBoostNotification` Edge Function to send push messages.
}



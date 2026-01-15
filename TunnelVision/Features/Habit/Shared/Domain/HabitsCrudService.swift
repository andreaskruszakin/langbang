import Foundation
import Supabase

/// Lightweight CRUD around `public.habits` using strongly typed models.
/// Use alongside the existing `HabitService` (which handles creation from HabitDraft).
@MainActor
final class HabitsCrudService {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(habitRepository: HabitRepositoryProtocol, sessionProvider: AuthSessionProviding) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
    }

    /// Returns current user's habits ordered by creation date desc.
    func listMine(limit: Int = 100) async throws -> [DBHabit] {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await self.habitRepository.fetchDBHabits(userId: uid, limit: limit)
    }

    /// Reads one habit by id (if visible to caller by RLS).
    func read(id: UUID) async throws -> DBHabit? {
        return try await self.habitRepository.fetchDBHabit(id: id)
    }

    /// Inserts a basic habit row; for richer creation prefer `HabitService.createHabit(from:)`.
    func insert(title: String?, emoji: String?, frequency: DBFrequencyType, type: DBHabitType?, timezone: String?, visibility: DBVisibility? = nil, visionGroupId: UUID? = nil) async throws -> DBHabit {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let payload: [String: AnyCodable] = [
            "user_id": AnyCodable(uid.uuidString),
            "title": AnyCodable(title as Any),
            "emoji": AnyCodable(normalizedEmoji(emoji) as Any),
            "frequency_type": AnyCodable(frequency.rawValue),
            "habit_type": AnyCodable(type?.rawValue as Any),
            "timezone": AnyCodable(timezone as Any),
            "visibility": AnyCodable(visibility?.rawValue as Any),
            "vision_group_id": AnyCodable(visionGroupId?.uuidString as Any)
        ]
        return try await self.habitRepository.insertHabit(payload: payload)
    }

    /// Updates mutable fields for a habit the caller owns.
    func update(id: UUID, title: String?, emoji: String?, frequency: DBFrequencyType?, type: DBHabitType?, timezone: String?, visibility: DBVisibility? = nil, visionGroupId: UUID? = nil) async throws -> DBHabit {
        guard sessionProvider.getCurrentSession()?.userId != nil else { throw ServiceError.notAuthenticated }
        let payload: [String: AnyCodable] = [
            "title": AnyCodable(title as Any),
            "emoji": AnyCodable(normalizedEmoji(emoji) as Any),
            "frequency_type": AnyCodable(frequency?.rawValue as Any),
            "habit_type": AnyCodable(type?.rawValue as Any),
            "timezone": AnyCodable(timezone as Any),
            "visibility": AnyCodable(visibility?.rawValue as Any),
            "vision_group_id": AnyCodable(visionGroupId?.uuidString as Any)
        ]
        return try await self.habitRepository.updateHabit(id: id, payload: payload)
    }

    /// Deletes a habit the caller owns. Child rows may cascade depending on FK setup.
    func delete(id: UUID) async throws {
        try await self.habitRepository.deleteHabit(id: id)
    }
    
    // MARK: - Vision Group Operations
    
    /// Counts how many habits belong to a specific vision group
    func countHabitsInVision(_ visionGroupId: UUID) async throws -> Int {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await self.habitRepository.countHabitsInVision(userId: uid, visionGroupId: visionGroupId)
    }
    
    /// Returns all habits that belong to a specific vision group
    func habitsInVision(_ visionGroupId: UUID) async throws -> [DBHabit] {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await self.habitRepository.fetchHabitsInVision(userId: uid, visionGroupId: visionGroupId)
    }
    
    /// Updates all habits from one vision group to another.
    /// Used when a vision is deleted to migrate habits to a fallback vision.
    func migrateHabitsToVision(from oldVisionId: UUID, to newVisionId: UUID) async throws -> Int {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await self.habitRepository.migrateHabitsToVision(userId: uid, fromOldVisionId: oldVisionId, toNewVisionId: newVisionId)
    }

    private func normalizedEmoji(_ emoji: String?) -> String {
        let trimmed = (emoji ?? "").trimmed
        return trimmed.isEmpty ? HabitDraft.defaultEmoji : trimmed
    }
}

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
    func listMine(limit: Int = 100) async throws -> [Habit] {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let habits = try await self.habitRepository.fetchHabits(userId: uid)
        // Sort and limit in memory if needed, but fetchHabits already does a lot.

        // Sort and limit in memory if needed, but fetchAllHabits already does a lot.
        // The legacy fetchDBHabits had sorting and limiting.
        return Array(habits.sorted(by: { $0.createdAt > $1.createdAt }).prefix(limit))
    }

    /// Reads one habit by id (if visible to caller by RLS).
    func read(id: UUID) async throws -> Habit? {
        return try await self.habitRepository.fetchHabit(id: id)
    }

    /// Inserts a basic habit row; for richer creation prefer `HabitService.createHabit(from:)`.
    func insert(title: String?, emoji: String?, frequency: FrequencyType, type: DBHabitType?, timezone: String?, visibility: DBVisibility? = nil, visionGroupId: UUID? = nil) async throws -> Habit {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        
        let habitType: HabitType = {
            switch type {
            case .some(.track): return .track
            case .some(.timer): return .timer
            default: return .schedule
            }
        }()
        
        let habitVisibility: Habit.HabitVisibility = visibility == .private ? .private : .public

        let habit = Habit(
            id: UUID(),
            userId: uid,
            title: title ?? "",
            emoji: normalizedEmoji(emoji),
            habitType: habitType,
            timezone: timezone ?? TimeZone.current.identifier,
            visibility: habitVisibility,
            visionGroupId: visionGroupId,
            createdAt: Date(),
            updatedAt: Date(),
            schedule: nil,
            timer: nil,
            trackGoal: nil,
            recurrence: Habit.RecurrenceData(frequency: frequency, days: []),
            reminders: []
        )
        
        return try await self.habitRepository.createHabit(habit)
    }

    /// Updates mutable fields for a habit the caller owns.
    func update(id: UUID, title: String?, emoji: String?, frequency: FrequencyType?, type: DBHabitType?, timezone: String?, visibility: DBVisibility? = nil, visionGroupId: UUID? = nil) async throws -> Habit {
        let habit = try await self.habitRepository.fetchHabit(id: id)
        
        // Update fields if provided
        // This is a bit simplified, usually you'd have a more robust update mechanism
        let updatedHabit = Habit(
            id: habit.id,
            userId: habit.userId,
            title: title ?? habit.title,
            emoji: emoji.map { normalizedEmoji($0) } ?? habit.emoji,
            habitType: type.map { t in
                switch t {
                case .track: return HabitType.track
                case .timer: return HabitType.timer
                case .schedule: return HabitType.schedule
                }
            } ?? habit.habitType,
            timezone: timezone ?? habit.timezone,
            visibility: visibility == .private ? .private : (visibility == .public ? .public : habit.visibility),
            visionGroupId: visionGroupId ?? habit.visionGroupId,
            createdAt: habit.createdAt,
            updatedAt: Date(),
            schedule: habit.schedule,
            timer: habit.timer,
            trackGoal: habit.trackGoal,
            recurrence: frequency.map { Habit.RecurrenceData(frequency: $0, days: habit.recurrence.days) } ?? habit.recurrence,
            reminders: habit.reminders
        )
        
        return try await self.habitRepository.updateHabit(updatedHabit)
    }

    /// Deletes a habit the caller owns. Child rows may cascade depending on FK setup.
    func delete(id: UUID) async throws {
        try await self.habitRepository.deleteHabit(id: id)
    }
    
    // MARK: - Vision Group Operations
    
    /// Counts how many habits belong to a specific vision group
    func countHabitsInVision(_ visionGroupId: UUID) async throws -> Int {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await self.habitRepository.fetchHabitCount(userId: uid, visionGroupId: visionGroupId).habitCount
    }
    
    /// Returns all habits that belong to a specific vision group
    func habitsInVision(_ visionGroupId: UUID) async throws -> [Habit] {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let habits = try await self.habitRepository.fetchHabits(userId: uid)
        // Sort and limit in memory if needed, but fetchHabits already does a lot.

        return habits.filter { $0.visionGroupId == visionGroupId }
    }
    
    /// Updates all habits from one vision group to another.
    /// Used when a vision is deleted to migrate habits to a fallback vision.
    func migrateHabitsToVision(from oldVisionId: UUID, to newVisionId: UUID) async throws -> Int {
        guard let uid = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        return try await self.habitRepository.updateHabits(userId: uid, fromOldVisionId: oldVisionId, toNewVisionId: newVisionId)
    }

    private func normalizedEmoji(_ emoji: String?) -> String {
        let trimmed = (emoji ?? "").trimmed
        return trimmed.isEmpty ? HabitDraft.defaultEmoji : trimmed
    }
}

import Foundation
import Supabase

/// CRUD helpers for `habit_occurrences`.
final class HabitOccurrencesService {
    private let habitRepository: HabitRepositoryProtocol
    private let getCurrentUserId: () -> UUID?

    init(
        habitRepository: HabitRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.habitRepository,
        getCurrentUserId: @escaping () -> UUID?
    ) {
        self.habitRepository = habitRepository
        self.getCurrentUserId = getCurrentUserId
    }

    /// Returns occurrences for a habit across a day-key range (inclusive).
    func list(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrenceRow] {
        try await self.habitRepository.fetchHabitOccurrences(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
    }

    /// Ensures an occurrence row exists for (habit, day_key). Returns the row.
    func upsert(habitId: UUID, dayKey: String, startAt: Date? = nil) async throws -> HabitOccurrenceRow {
        return try await self.habitRepository.upsertHabitOccurrence(habitId: habitId, dayKey: dayKey, startAt: startAt)
    }

    /// Updates start/end times for an existing occurrence.
    func updateTimes(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrenceRow {
        return try await self.habitRepository.updateHabitOccurrenceTimes(
            id: id,
            startAt: startAt,
            endAt: endAt
        )
    }

    func delete(id: UUID) async throws {
        try await self.habitRepository.deleteHabitOccurrence(id: id)
    }
}



import Foundation
import Supabase

/// CRUD helpers for `habit_occurrences`.
final class HabitOccurrencesService {
    private let client: SupabaseClient
    private let repository: RepositoryProtocol
    private let getCurrentUserId: () -> UUID?

    init(
        client: SupabaseClient,
        repository: RepositoryProtocol = SupabaseManager.shared.repositoryRegistry.repository,
        getCurrentUserId: @escaping () -> UUID?
    ) {
        self.client = client
        self.repository = repository
        self.getCurrentUserId = getCurrentUserId
    }

    /// Returns occurrences for a habit across a day-key range (inclusive).
    func list(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrenceRow] {
        try await repository.fetchHabitOccurrences(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
    }

    /// Ensures an occurrence row exists for (habit, day_key). Returns the row.
    func upsert(habitId: UUID, dayKey: String, startAt: Date? = nil) async throws -> HabitOccurrenceRow {
        return try await repository.upsertHabitOccurrence(habitId: habitId, dayKey: dayKey, startAt: startAt)
    }

    /// Updates start/end times for an existing occurrence.
    func updateTimes(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrenceRow {
        return try await repository.updateHabitOccurrenceTimes(
            id: id,
            startAt: startAt,
            endAt: endAt
        )
    }

    func delete(id: UUID) async throws {
        try await repository.deleteHabitOccurrence(id: id)
    }
}



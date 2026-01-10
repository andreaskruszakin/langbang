import Foundation
import Supabase

/// CRUD helpers for `habit_progress`.
final class HabitProgressService {
    private let client: SupabaseClient
    private let repository: RepositoryProtocol

    init(
        client: SupabaseClient,
        repository: RepositoryProtocol = SupabaseManager.shared.repositoryRegistry.repository
    ) {
        self.client = client
        self.repository = repository
    }

    /// Returns progress rows for an occurrence.
    func list(occurrenceId: UUID) async throws -> [DBHabitProgress] {
        try await repository.fetchHabitProgressList(occurrenceId: occurrenceId)
    }

    /// Upserts a progress row for an occurrence.
    func upsert(occurrenceId: UUID, value: Double, unit: DBProgressUnit, completed: Bool) async throws -> DBHabitProgress {
        let iso = ISO8601DateFormatter()
        let completedAt = completed ? iso.string(from: Date()) : nil
        
        if let existingId = try? await currentId(occurrenceId: occurrenceId) {
            return try await repository.updateHabitProgress(
                id: existingId,
                value: value,
                unit: unit.rawValue,
                completed: completed,
                completedAt: completedAt
            )
        }
        
        return try await repository.insertHabitProgress(
            occurrenceId: occurrenceId,
            value: value,
            unit: unit.rawValue,
            completed: completed,
            completedAt: completedAt
        )
    }

    func delete(occurrenceId: UUID) async throws {
        try await repository.deleteHabitProgress(occurrenceId: occurrenceId)
    }

    private func currentId(occurrenceId: UUID) async throws -> UUID? {
        try await repository.fetchHabitProgressId(occurrenceId: occurrenceId)
    }
}



import Foundation
import Supabase

// MARK: - Protocol

protocol HabitEtagServiceType {
    func fetchServerEtag(habitId: UUID, dayKey: String) async throws -> Date?
    func assertNotConflicted(habitId: UUID, dayKey: String, clientEtag: Date?) async throws
}

// MARK: - Implementation

final class HabitEtagService: HabitEtagServiceType {
    private let repository: RepositoryProtocol

    init(repository: RepositoryProtocol = SupabaseManager.shared.repository) {
        self.repository = repository
    }

    func fetchServerEtag(habitId: UUID, dayKey: String) async throws -> Date? {
        try await repository.fetchHabitOccurrenceEtag(
            habitId: habitId,
            dayKey: DayKeyUtils.sanitize(dayKey)
        )
    }

    func assertNotConflicted(habitId: UUID, dayKey: String, clientEtag: Date?) async throws {
        guard let clientEtag else { return }
        if let serverEtag = try await fetchServerEtag(habitId: habitId, dayKey: dayKey),
           serverEtag > clientEtag {
            throw ServiceError.conflict
        }
    }
}

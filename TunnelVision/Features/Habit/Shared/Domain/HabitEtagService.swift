import Foundation
import Supabase

// MARK: - Protocol

protocol HabitEtagServiceType {
    func fetchServerEtag(habitId: UUID, dayKey: String) async throws -> Date?
    func assertNotConflicted(habitId: UUID, dayKey: String, clientEtag: Date?) async throws
}

// MARK: - Implementation

final class HabitEtagService: HabitEtagServiceType {
    private let habitRepository: HabitRepositoryProtocol

    init(habitRepository: HabitRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.habitRepository) {
        self.habitRepository = habitRepository
    }

    func fetchServerEtag(habitId: UUID, dayKey: String) async throws -> Date? {
        try await habitRepository.fetchHabitOccurrenceEtag(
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

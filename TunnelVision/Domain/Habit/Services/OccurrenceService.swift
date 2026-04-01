import Foundation

/// Default implementation of OccurrenceServiceProtocol for habit occurrence mutations.
/// Creates and updates HabitOccurrence records through the repository.
public final class OccurrenceService: OccurrenceServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let shieldRepository: ShieldRepositoryProtocol
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        shieldRepository: ShieldRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.shieldRepository = shieldRepository
    }
    
    public func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {
        guard let viewerId = sessionProvider.getCurrentSession()?.userId else {
            throw DomainError.notAuthenticated
        }

        let dayKey = DomainDateUtils.dayKey(for: date)

        // Buddy participants should not mutate owner occurrence timing rows.
        if let habit = try? await habitRepository.fetchHabit(id: habitId), habit.userId == viewerId {
            let existing = try await habitRepository.getOrCreateOccurrence(habitId: habitId, dayKey: dayKey)
            if existing.startAt == nil {
                let updated = HabitOccurrence(
                    id: existing.id,
                    habitId: existing.habitId,
                    dayKey: existing.dayKey,
                    startAt: Date.now,
                    endAt: existing.endAt,
                    updatedAt: Date.now,
                    progress: existing.progress
                )
                _ = try await habitRepository.updateHabitOccurrence(updated)
            }
        }

        // Clear any local reset flag once a start succeeds.
        shieldRepository.clearReset(habitId: habitId, dayKey: dayKey)
    }
    
    @discardableResult
    public func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion {
        guard let viewerId = sessionProvider.getCurrentSession()?.userId else {
            throw DomainError.notAuthenticated
        }

        let dayKey = DomainDateUtils.dayKey(for: date)
        let now = Date.now

        // Shared habits can be completed by buddy participants; only owners can mutate occurrence timing rows.
        if let habit = try? await habitRepository.fetchHabit(id: habitId), habit.userId == viewerId {
            let existing = try await habitRepository.getOrCreateOccurrence(habitId: habitId, dayKey: dayKey)
            let updated = HabitOccurrence(
                id: existing.id,
                habitId: existing.habitId,
                dayKey: existing.dayKey,
                startAt: existing.startAt ?? now,
                endAt: now,
                updatedAt: now,
                progress: existing.progress
            )
            _ = try await habitRepository.updateHabitOccurrence(updated)
        }
        
        // Upsert progress by habit/day to avoid duplicate progress rows that can
        // mask completion state when reloading past days. For buddy participants,
        // this writes to per-user buddy progress.
        try await habitRepository.updateHabitProgress(
            habitId: habitId,
            dayKey: dayKey,
            value: 1.0,
            unit: ProgressUnit.percent.rawValue,
            completed: true,
            isSkipped: false
        )
        
        return HabitCompletion(dayKey: dayKey)
    }
    
    public func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {
        guard let viewerId = sessionProvider.getCurrentSession()?.userId else {
            throw DomainError.notAuthenticated
        }

        let dayKey = DomainDateUtils.dayKey(for: date)

        if let habit = try? await habitRepository.fetchHabit(id: habitId), habit.userId == viewerId {
            let occurrences = try await habitRepository.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
            for occurrence in occurrences {
                try await habitRepository.deleteHabitOccurrence(id: occurrence.id)
            }
            return
        }

        // Buddy users only clear their own completion state.
        try await habitRepository.updateHabitProgress(
            habitId: habitId,
            dayKey: dayKey,
            value: 0,
            unit: ProgressUnit.percent.rawValue,
            completed: false,
            isSkipped: false
        )
    }
    
    public func skip(habitId: UUID, date: Date) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            throw DomainError.notAuthenticated
        }
        
        let dayKey = DomainDateUtils.dayKey(for: date)
        try await habitRepository.updateHabitProgress(
            habitId: habitId,
            dayKey: dayKey,
            value: 0,
            unit: ProgressUnit.percent.rawValue,
            completed: false,
            isSkipped: true
        )
    }
    
    public func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            throw DomainError.notAuthenticated
        }

        let dayKey = DomainDateUtils.dayKey(for: date)
        // Upsert progress by habit/day to avoid unique constraint violations on occurrence_id.
        try await habitRepository.updateHabitProgress(
            habitId: habitId,
            dayKey: dayKey,
            value: ratio,
            unit: ProgressUnit.percent.rawValue,
            completed: ratio >= 1.0,
            isSkipped: false
        )
    }
}

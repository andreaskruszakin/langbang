import Foundation

/// Default implementation of OccurrenceServiceType for habit occurrence mutations.
/// Creates and updates HabitOccurrence records through the repository.
public final class OccurrenceService: OccurrenceServiceType {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
    }
    
    public func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            throw OccurrenceError.notAuthenticated
        }
        
        let dayKey = date.tv_dayKey()
        
        // Check if occurrence already exists
        let existingOccurrences = try await habitRepository.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
        
        if let existing = existingOccurrences.first {
            // Update with start time if not already started
            if existing.startAt == nil {
                let updated = HabitOccurrence(
                    id: existing.id,
                    habitId: existing.habitId,
                    dayKey: existing.dayKey,
                    startAt: Date(),
                    endAt: existing.endAt,
                    updatedAt: Date(),
                    progress: existing.progress
                )
                _ = try await habitRepository.updateHabitOccurrence(updated)
            }
        } else {
            // Create new occurrence
            let occurrence = HabitOccurrence(
                id: UUID(),
                habitId: habitId,
                dayKey: dayKey,
                startAt: Date(),
                endAt: nil,
                updatedAt: Date(),
                progress: nil
            )
            _ = try await habitRepository.createHabitOccurrence(occurrence)
        }
    }
    
    @discardableResult
    public func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion {
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            throw OccurrenceError.notAuthenticated
        }
        
        let dayKey = date.tv_dayKey()
        let now = Date()
        
        // Fetch or create occurrence
        let existingOccurrences = try await habitRepository.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
        let occurrenceId: UUID
        
        if let existing = existingOccurrences.first {
            occurrenceId = existing.id
            // Update occurrence with end time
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
        } else {
            // Create new completed occurrence
            let occurrence = HabitOccurrence(
                id: UUID(),
                habitId: habitId,
                dayKey: dayKey,
                startAt: now,
                endAt: now,
                updatedAt: now,
                progress: nil
            )
            occurrenceId = occurrence.id
            _ = try await habitRepository.createHabitOccurrence(occurrence)
        }
        
        // Create or update progress to mark as completed
        let progressData = HabitOccurrence.ProgressData(
            id: UUID(),
            value: 1.0,
            unit: .percent,
            completed: true,
            completedAt: now,
            isSkipped: false,
            updatedAt: now
        )
        _ = try await habitRepository.createHabitProgress(progressData, occurrenceId: occurrenceId)
        
        return HabitCompletion(dayKey: dayKey)
    }
    
    public func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            throw OccurrenceError.notAuthenticated
        }
        
        let dayKey = date.tv_dayKey()
        
        // Find and delete the occurrence
        let occurrences = try await habitRepository.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
        for occurrence in occurrences {
            try await habitRepository.deleteHabitOccurrence(id: occurrence.id)
        }
    }
    
    public func skip(habitId: UUID, date: Date) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            throw OccurrenceError.notAuthenticated
        }
        
        let dayKey = date.tv_dayKey()
        
        // Create an occurrence marked as skipped (no start/end time, no progress)
        let occurrence = HabitOccurrence(
            id: UUID(),
            habitId: habitId,
            dayKey: dayKey,
            startAt: nil,
            endAt: nil,
            updatedAt: Date(),
            progress: nil
        )
        _ = try await habitRepository.createHabitOccurrence(occurrence)
    }
    
    public func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws {
        guard sessionProvider.getCurrentSession()?.userId != nil else {
            throw OccurrenceError.notAuthenticated
        }
        
        let dayKey = date.tv_dayKey()
        let now = Date()
        
        // Fetch or create occurrence
        let existingOccurrences = try await habitRepository.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
        let occurrenceId: UUID
        
        if let existing = existingOccurrences.first {
            occurrenceId = existing.id
        } else {
            // Create new occurrence for progress
            let occurrence = HabitOccurrence(
                id: UUID(),
                habitId: habitId,
                dayKey: dayKey,
                startAt: now,
                endAt: nil,
                updatedAt: now,
                progress: nil
            )
            occurrenceId = occurrence.id
            _ = try await habitRepository.createHabitOccurrence(occurrence)
        }
        
        // Update progress
        let progressData = HabitOccurrence.ProgressData(
            id: UUID(),
            value: ratio,
            unit: .percent,
            completed: ratio >= 1.0,
            completedAt: ratio >= 1.0 ? now : nil,
            isSkipped: false,
            updatedAt: now
        )
        _ = try await habitRepository.createHabitProgress(progressData, occurrenceId: occurrenceId)
    }
}

enum OccurrenceError: Error {
    case notAuthenticated
}


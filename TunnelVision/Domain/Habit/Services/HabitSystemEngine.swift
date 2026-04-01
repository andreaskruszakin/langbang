import Foundation

/// Unified engine for background habit lifecycle management.
/// Handles auto-starting scheduled habits and retroactive completion of missed sessions.
@MainActor
public final class HabitSystemEngine: HabitSystemEngineProtocol, Sendable {
    private let habitRepository: HabitRepositoryProtocol
    private let shieldRepository: ShieldRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let persistedTimerRepository: PersistedTimerRepositoryProtocol
    
    private var isRunning = false

    public init(
        habitRepository: HabitRepositoryProtocol,
        shieldRepository: ShieldRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        persistedTimerRepository: PersistedTimerRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.shieldRepository = shieldRepository
        self.sessionProvider = sessionProvider
        self.persistedTimerRepository = persistedTimerRepository
    }
    
    // MARK: - Public API
    
    /// Main entry point for background maintenance (e.g. on app launch or background refresh).
    public func performMaintenance() async {
        guard !isRunning, let userId = sessionProvider.getCurrentSession()?.userId else { return }
        isRunning = true
        defer { isRunning = false }
        
        do {
            if let syncingRepo = habitRepository as? SyncingHabitRepository {
                await syncingRepo.flushPendingMutations()
            }
            
            let allHabits = try await habitRepository.fetchHabits(userId: userId)
            let today = Date.now
            
            for habit in allHabits where habit.habitType == .schedule {
                let tz = TimeZone(identifier: habit.timezone) ?? .current
                let dayKey = DomainDateUtils.dayKey(for: today, timeZone: tz)
                try await processScheduleHabit(habit, dayKey: dayKey, now: today, timezone: tz)
            }
        } catch {
        }
    }
    
    // MARK: - Private Logic
    
    private func processScheduleHabit(_ habit: Habit, dayKey: String, now: Date, timezone: TimeZone) async throws {
        guard let schedule = habit.schedule else { return }
        
        let occurrences = try await habitRepository.fetchHabitOccurrences(habitId: habit.id, dayKey: dayKey)
        let occurrence = occurrences.first
        
        if let progress = occurrence?.progress, progress.completed || progress.isSkipped {
            return
        }
        
        guard let dayStart = DomainDateUtils.startOfDay(for: now, timeZone: timezone) else { return }
        let windowStart = dayStart.addingTimeInterval(TimeInterval(DomainDateUtils.secondsSinceMidnight(schedule.fromTime.asString) ?? 0))
        var windowEnd = dayStart.addingTimeInterval(TimeInterval(DomainDateUtils.secondsSinceMidnight(schedule.toTime.asString) ?? 0))
        if windowEnd <= windowStart { windowEnd = windowEnd.addingTimeInterval(86400) }
        
        // Auto-start
        if now >= windowStart && now < windowEnd && occurrence?.startAt == nil {
            try await startHabit(habit, dayKey: dayKey, startAt: windowStart)
            return
        }
        
        // Retro-complete
        if now >= windowEnd, occurrence?.startAt != nil, occurrence?.endAt == nil {
            try await completeHabit(habitId: habit.id, date: now)
        }
    }
    
    private func startHabit(_ habit: Habit, dayKey: String, startAt: Date) async throws {
        // Upsert by habit/day to avoid unique constraint violations when occurrence already exists.
        _ = try await habitRepository.createHabitOccurrence(habitId: habit.id, dayKey: dayKey, startAt: startAt)
    }
    
    private func completeHabit(habitId: UUID, date: Date) async throws {
        let dayKey = DomainDateUtils.dayKey(for: date)
        let now = Date.now
        
        let existingOccurrences = try await habitRepository.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
        guard let existing = existingOccurrences.first else { return }
        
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
        
        let progressData = HabitOccurrence.ProgressData(
            id: UUID(),
            value: 1.0,
            unit: .percent,
            completed: true,
            completedAt: now,
            isSkipped: false,
            updatedAt: now
        )
        _ = try await habitRepository.createHabitProgress(progressData, occurrenceId: existing.id)
    }
}

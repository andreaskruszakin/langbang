import Foundation

/// Unified engine for background habit lifecycle management.
/// Handles auto-starting scheduled habits and retroactive completion of missed sessions.
@MainActor
public final class HabitSystemEngine: Sendable {
    private let habitRepository: HabitRepositoryProtocol
    private let shieldRepository: ShieldRepository
    private let sessionProvider: AuthSessionProviding
    private let persistedTimerRepository: PersistedTimerRepository
    
    private var isRunning = false
    private let calendar = Date.tv_calendar

    public init(
        habitRepository: HabitRepositoryProtocol,
        shieldRepository: ShieldRepository,
        sessionProvider: AuthSessionProviding,
        persistedTimerRepository: PersistedTimerRepository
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
        
        #if DEBUG
        print("⚙️ [HabitSystemEngine] Starting maintenance for user \(userId)...")
        #endif
        
        do {
            // 1. Flush pending mutations (Optimistic UI -> Reality)
            if let syncingRepo = habitRepository as? SyncingHabitRepository {
                await syncingRepo.flushPendingMutations()
            }
            
            // 2. Load current state
            let allHabits = try await habitRepository.fetchHabits(userId: userId)
            let today = Date()
            
            // 3. Process each schedule habit
            for habit in allHabits where habit.habitType == .schedule {
                let tz = TimeZone(identifier: habit.timezone) ?? .current
                let dayKey = today.toDayKey(timeZone: tz)
                
                // Retroactive completions & Auto-starts
                try await processScheduleHabit(habit, dayKey: dayKey, now: today, timezone: tz)
            }
            
            #if DEBUG
            print("✅ [HabitSystemEngine] Maintenance complete.")
            #endif
        } catch {
            #if DEBUG
            print("❌ [HabitSystemEngine] Maintenance failed: \(error.localizedDescription)")
            #endif
        }
    }
    
    // MARK: - Private Logic
    
    private func processScheduleHabit(_ habit: Habit, dayKey: String, now: Date, timezone: TimeZone) async throws {
        guard let schedule = habit.schedule else { return }
        
        // 1. Fetch current occurrence for this habit/day
        let occurrences = try await habitRepository.fetchHabitOccurrences(habitId: habit.id, dayKey: dayKey)
        let occurrence = occurrences.first
        
        // Skip if already completed or skipped
        if let progress = occurrence?.progress, progress.completed || progress.isSkipped {
            return
        }
        
        // 2. Define schedule window dates
        guard let dayStart = AppFormatters.localDayStart(for: now, timezone: timezone) else { return }
        let windowStart = dayStart.addingTimeInterval(TimeInterval(AppFormatters.secondsSinceMidnight(schedule.fromTime.asString) ?? 0))
        var windowEnd = dayStart.addingTimeInterval(TimeInterval(AppFormatters.secondsSinceMidnight(schedule.toTime.asString) ?? 0))
        if windowEnd <= windowStart { windowEnd = windowEnd.addingTimeInterval(86400) }
        
        // 3. Check for AUTO-START
        // If we are within the window and not started yet -> Start it
        if now >= windowStart && now < windowEnd && occurrence?.startAt == nil {
            #if DEBUG
            print("🚀 [HabitSystemEngine] Auto-starting habit: \(habit.title)")
            #endif
            try await startHabit(habit, dayKey: dayKey, startAt: windowStart)
            return
        }
        
        // 4. Check for RETROACTIVE COMPLETION
        // If the window has passed and it was started but not finished -> Complete it
        if now >= windowEnd, let startAt = occurrence?.startAt, occurrence?.endAt == nil {
            #if DEBUG
            print("🏁 [HabitSystemEngine] Retro-completing habit: \(habit.title)")
            #endif
            try await completeHabit(habitId: habit.id, date: now)
        }
    }
    
    private func startHabit(_ habit: Habit, dayKey: String, startAt: Date) async throws {
        // We use the repository directly to avoid circular dependency with OccurrenceService
        // but typically starting a habit also involves triggering Shields if the app is open.
        let occurrence = HabitOccurrence(
            id: UUID(),
            habitId: habit.id,
            dayKey: dayKey,
            startAt: startAt,
            endAt: nil,
            updatedAt: Date(),
            progress: nil
        )
        _ = try await habitRepository.createHabitOccurrence(occurrence)
        
        // If app is currently foregrounded, we might want to tell the shield repo
        // This is a side effect usually handled by OccurrenceService, but here we are in background logic.
    }
    
    private func completeHabit(habitId: UUID, date: Date) async throws {
        let dayKey = date.tv_dayKey()
        let now = Date()
        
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

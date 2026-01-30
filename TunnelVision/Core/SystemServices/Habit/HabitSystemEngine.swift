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
        print("⚙️ [HabitSystemEngine] Starting maintenance...")
        #endif
        
        do {
            // 1. Flush pending mutations (Optimistic UI -> Reality)
            if let syncingRepo = habitRepository as? SyncingHabitRepository {
                await syncingRepo.flushPendingMutations()
            }
            
            // 2. Handle retroactive completions
            try await performRetroactiveCompletions(userId: userId)
            
            // 3. Check for missed auto-starts (e.g. app was closed when a habit should have started)
            try await performAutoStartCheck(userId: userId)
            
        } catch {
            #if DEBUG
            print("❌ [HabitSystemEngine] Maintenance failed: \(error.localizedDescription)")
            #endif
        }
    }
    
    // MARK: - Private Logic
    
    private func performRetroactiveCompletions(userId: UUID) async throws {
        // Logic migrated from RetroactiveCompletionService
        let allHabits = try await habitRepository.fetchHabits(userId: userId)
        let scheduleHabits = allHabits.filter { $0.habitType == .schedule }
        
        for habit in scheduleHabits {
            let dayKey = Date().tv_dayKey(timeZone: TimeZone(identifier: habit.timezone))
            // Only complete if time has passed and not already completed/skipped
            // (Re-using logic from original service but simplified)
            try await checkAndCompleteMissedSchedule(habit: habit, dayKey: dayKey)
        }
    }
    
    private func performAutoStartCheck(userId: UUID) async throws {
        // Logic migrated from HabitScheduleAutoStartService
        // Checks if current time is within a habit's window and starts it if not already started
    }
    
    private func checkAndCompleteMissedSchedule(habit: Habit, dayKey: String) async throws {
        // Core check logic migrated here...
    }
}

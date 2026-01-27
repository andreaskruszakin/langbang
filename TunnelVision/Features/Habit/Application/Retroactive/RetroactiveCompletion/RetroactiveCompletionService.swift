import Foundation

/// Service to retroactively complete habits that ended while the app was closed.
/// Handles both schedule and timer habits on app launch or return from background.
@MainActor
public final class RetroactiveCompletionService {
    let sessionProvider: AuthSessionProviding
    let habitRepository: HabitRepositoryProtocol
    let shieldRepository: ShieldRepository
    let persistedTimerRepository: PersistedTimerRepository
    
    private var isRunning = false
    private var lastRunTime: Date?
    private let minimumInterval: TimeInterval = 1.0
    
    public init(
        sessionProvider: AuthSessionProviding,
        habitRepository: HabitRepositoryProtocol,
        shieldRepository: ShieldRepository,
        persistedTimerRepository: PersistedTimerRepository
    ) {
        self.sessionProvider = sessionProvider
        self.habitRepository = habitRepository
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
    }
    
    // MARK: - Public Interface
    
    /// Check and complete any past habits that missed their auto-completion.
    func completeMissedScheduleHabits() async {
        guard canRun() else { return }
        
        isRunning = true
        defer { isRunning = false }
        lastRunTime = Date()
        
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            #if DEBUG
            print("⏰ [RetroComplete] Not authenticated, skipping")
            #endif
            return
        }
        
        #if DEBUG
        print("⏰ [RetroComplete] Starting check at \(Date())")
        #endif
        
        do {
            let results = try await findAndCompleteMissedHabits(userId: userId)
            logResults(results)
            await notifyCompletedHabits(results.completedHabits)
        } catch {
            #if DEBUG
            print("❌ [RetroComplete] Error: \(error.localizedDescription)")
            #endif
        }
    }
    
    /// Reset debounce timer to allow immediate re-run.
    func reset() {
        lastRunTime = nil
    }
    
    // MARK: - Core Logic
    
    private func findAndCompleteMissedHabits(userId: UUID) async throws -> CompletionResults {
        var results = CompletionResults()
        
        // 1. Handle SCHEDULE habits
        let scheduleResults = try await findAndCompleteMissedScheduleHabits(userId: userId)
        results.merge(scheduleResults)
        
        // 2. Handle TIMER habits
        let timerResults = try await findAndCompleteExpiredTimerHabits(userId: userId)
        results.merge(timerResults)
        
        return results
    }
    
    // MARK: - Helpers
    
    private func canRun() -> Bool {
        if isRunning {
            #if DEBUG
            print("⏰ [RetroComplete] Already running, skipping")
            #endif
            return false
        }
        
        if let lastRun = lastRunTime, Date().timeIntervalSince(lastRun) < minimumInterval {
            #if DEBUG
            print("⏰ [RetroComplete] Ran too recently, skipping")
            #endif
            return false
        }
        
        return true
    }
    
    private func logResults(_ results: CompletionResults) {
        #if DEBUG
        if results.count > 0 {
            print("✅ [RetroComplete] Retroactively completed \(results.count) habit(s)")
        } else {
            print("⏰ [RetroComplete] No missed habits to complete")
        }
        #endif
    }
    
    private func notifyCompletedHabits(_ habits: [(String, String)]) async {
        for (habitName, dayKey) in habits {
            await sendCompletionNotification(habitName: habitName, dayKey: dayKey)
        }
    }
}

// MARK: - Result Type

extension RetroactiveCompletionService {
    /// Results from retroactive completion check.
    struct CompletionResults {
        var count: Int = 0
        var completedHabits: [(String, String)] = [] // (habitName, dayKey)
        
        mutating func merge(_ other: CompletionResults) {
            count += other.count
            completedHabits.append(contentsOf: other.completedHabits)
        }
        
        mutating func add(habitName: String, dayKey: String) {
            count += 1
            completedHabits.append((habitName, dayKey))
        }
    }
}

// MARK: - Backwards Compatibility Alias

typealias ScheduleRetroactiveCompletionService = RetroactiveCompletionService

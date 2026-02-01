import Foundation

public protocol RecoverableTimerCoordinator: AnyObject {
    func reconcileActiveTimerBlocks() async
}

/// Standalone service in Core responsible for recovering active timer blocking
/// sessions after an app kill or restart (cold launch).
@MainActor
public final class RecoverableTimerCoordinatorImpl: RecoverableTimerCoordinator {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let persistedTimerRepository: PersistedTimerRepository
    private let shieldRepository: ShieldRepositoryProtocol
    
    /// The coordinator used to re-apply blocking sessions.
    /// We use a weak reference or a late-bound property if needed to avoid circularity,
    /// but usually, the recovery coordinator is a consumer of the blocking coordinator.
    private var blockingCoordinator: BlockingCoordinator?
    
    /// Guards against concurrent reconciliation calls
    private var isReconciling = false
    private var hasReconciledThisLaunch = false
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        persistedTimerRepository: PersistedTimerRepository,
        shieldRepository: ShieldRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.persistedTimerRepository = persistedTimerRepository
        self.shieldRepository = shieldRepository
    }
    
    /// Configures the coordinator with the blocking coordinator.
    /// Called during dependency injection setup.
    public func configure(blockingCoordinator: BlockingCoordinator) {
        self.blockingCoordinator = blockingCoordinator
    }
    
    // MARK: - RecoverableTimerCoordinator
    
    /// Re-applies blocking for active timer habits after cold launch.
    /// This is CRITICAL for maintaining blocking when app is killed and relaunched.
    /// Uses two recovery methods:
    /// 1. Local persistence (fast, always available)
    /// 2. Database query (authoritative, slower)
    public func reconcileActiveTimerBlocks() async {
        // ⛔ Prevent concurrent/repeated reconciliation
        guard !isReconciling else { return }
        guard !hasReconciledThisLaunch else { return }
        
        isReconciling = true
        defer {
            isReconciling = false
            hasReconciledThisLaunch = true
        }
        
        #if DEBUG
        print("🔄 [RecoverableTimerCoordinator] Starting reconciliation...")
        #endif
        
        // ✅ STEP 1: Try local persistence FIRST (fast recovery)
        await reconcileFromLocalPersistence()
        
        // ✅ STEP 2: Then verify/sync with database (authoritative)
        await reconcileFromDatabase()
    }
    
    // MARK: - Private Recovery Methods
    
    /// Recovers active timer blocking from local persistence (fast, immediate)
    private func reconcileFromLocalPersistence() async {
        let validTimers = persistedTimerRepository.getValidActiveTimers()
        guard !validTimers.isEmpty else { return }
        
        #if DEBUG
        print("💾 [RecoverableTimerCoordinator] Recovering \(validTimers.count) timer(s) from local persistence")
        #endif
        
        let now = Date()
        var recoveredCount = 0
        
        for timer in validTimers {
            guard let habitId = UUID(uuidString: timer.habitId) else { continue }
            
            // Skip if already blocking this habit
            guard let blockingCoordinator = blockingCoordinator,
                  !blockingCoordinator.isBlockingActive(for: habitId) else { continue }
            
            let endAt = timer.startAt.addingTimeInterval(TimeInterval(timer.durationSeconds))
            let remaining = max(0, endAt.timeIntervalSince(now))
            
            // Map tokens back to payloads
            var payloads: [HabitBlockPayload] = []
            if !timer.appTokens.isEmpty {
                payloads.append(HabitBlockPayload(habitId: habitId, itemType: .app, identifiers: timer.appTokens))
            }
            if !timer.categoryTokens.isEmpty {
                payloads.append(HabitBlockPayload(habitId: habitId, itemType: .category, identifiers: timer.categoryTokens))
            }
            
            if payloads.isEmpty { continue }
            
            let success = await blockingCoordinator.startBlocking(
                habitId: habitId,
                payloads: payloads,
                duration: remaining
            )
            
            if success {
                recoveredCount += 1
                // Also ensure shield context is set for the first recovered habit
                if recoveredCount == 1 {
                    shieldRepository.setActiveHabit(id: habitId, name: timer.habitName, emoji: timer.habitEmoji)
                }
            }
        }
        
        #if DEBUG
        if recoveredCount > 0 {
            print("💾 [RecoverableTimerCoordinator] Recovered \(recoveredCount) timer block(s) from local storage")
        }
        #endif
    }
    
    private func reconcileFromDatabase() async {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return }
        guard let blockingCoordinator = blockingCoordinator else { return }
        
        // Calculate today's day_key to filter only current occurrences
        let todayKey = Date().tv_dayKey(timeZone: nil)
        
        do {
            async let habitsTask = habitRepository.fetchHabits(userId: userId)
            async let occsTask = habitRepository.fetchHabitOccurrences(userId: userId, fromDayKey: todayKey, toDayKey: todayKey)
            
            let (habits, occs) = try await (habitsTask, occsTask)
            let habitMap = Dictionary(habits.map { ($0.id, $0) }, uniquingKeysWith: { h1, h2 in
                return h1.updatedAt > h2.updatedAt ? h1 : h2
            })
            
            // Filter for active timer habits only
            let activePairs = occs.compactMap { occ -> (HabitOccurrence, Habit)? in
                guard let habit = habitMap[occ.habitId],
                      habit.habitType == .timer,
                      occ.startAt != nil else { return nil }
                return (occ, habit)
            }
            
            guard !activePairs.isEmpty else { return }
            
            let now = Date()
            var reconciledCount = 0
            var firstReconciledHabit: (id: UUID, name: String, emoji: String)? = nil
            
            for (occ, habit) in activePairs {
                // Skip if already blocking
                if blockingCoordinator.isBlockingActive(for: occ.habitId) { continue }
                
                guard let startAt = occ.startAt else { continue }
                let durationSeconds = habit.timer?.durationSeconds ?? 0
                
                guard durationSeconds > 0 else { continue }
                
                // Skip completed/skipped habits
                if let progress = occ.progress,
                   progress.completed || progress.isSkipped {
                    continue
                }
                
                // Skip paused habits
                let breakReader = HabitBreakStateReader(shieldRepository: shieldRepository)
                if breakReader.breakStartTime(habitId: occ.habitId) != nil {
                    continue
                }
                
                let endAt = startAt.addingTimeInterval(TimeInterval(durationSeconds))
                guard endAt > now else { continue }
                
                let remaining = max(0, endAt.timeIntervalSince(now))
                
                // Fetch blocks for this habit to re-apply
                // Note: This adds one network call per active habit during recovery.
                // In a future refactor, we could fetch all blocks in one query.
                let payloads = try await fetchBlocks(for: habit.id)
                guard !payloads.isEmpty else { continue }
                
                let success = await blockingCoordinator.startBlocking(
                    habitId: habit.id,
                    payloads: payloads,
                    duration: remaining
                )
                
                if success {
                    reconciledCount += 1
                    if firstReconciledHabit == nil {
                        firstReconciledHabit = (id: habit.id, name: habit.title, emoji: habit.emoji)
                    }
                }
            }
            
            // ✅ Ensure shield context is set after reconciliation
            if let first = firstReconciledHabit {
                shieldRepository.setActiveHabit(id: first.id, name: first.name, emoji: first.emoji)
            }
            
            #if DEBUG
            if reconciledCount > 0 {
                print("✅ [RecoverableTimerCoordinator] RECONCILIATION COMPLETE: \(reconciledCount) timer block(s) restored from DB")
            }
            #endif
        } catch {
            #if DEBUG
            print("❌ [RecoverableTimerCoordinator] reconcileFromDatabase FAILED: \(error)")
            #endif
        }
    }
    
    /// Helper to fetch blocks from repository
    private func fetchBlocks(for habitId: UUID) async throws -> [HabitBlockPayload] {
        // We reuse the existing repository methods but map to Core models
        let blocks = try await habitRepository.fetchHabitBlocks(habitId: habitId)
        return blocks.compactMap { block -> HabitBlockPayload? in
            let itemType: BlockItemType = (block.itemType == "app") ? .app : .category
            return HabitBlockPayload(habitId: habitId, itemType: itemType, identifiers: block.identifiers)
        }
    }
}

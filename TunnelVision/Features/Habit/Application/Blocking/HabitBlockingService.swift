import Foundation

/// Coordinates app blocking for timer/schedule habits.
/// Integrates with AppBlockingManager and HabitBlockConfigService.
@MainActor
final class HabitBlockingService {
    private let blockingManager: AppBlockingManager
    private let blockConfigService: HabitBlockConfigService
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let shieldRepository: ShieldRepository
    private let persistedTimerRepository: PersistedTimerRepository
    
    /// Tracks which habits have active blocking (habitId set)
    private var activeHabitBlocks: Set<UUID> = []
    
    /// Guards against concurrent reconciliation calls
    private var isReconciling = false
    private var hasReconciledThisLaunch = false
    
    init(
        blockingManager: AppBlockingManager,
        blockConfigService: HabitBlockConfigService,
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        shieldRepository: ShieldRepository,
        persistedTimerRepository: PersistedTimerRepository
    ) {
        self.blockingManager = blockingManager
        self.blockConfigService = blockConfigService
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.shieldRepository = shieldRepository
        self.persistedTimerRepository = persistedTimerRepository
    }
    
    // MARK: - Public API
    
    /// Starts app blocking for a habit using provided payloads.
    @discardableResult
    func startBlocking(
        habitId: UUID,
        payloads: [HabitBlockPayload],
        duration: TimeInterval? = nil
    ) async -> Bool {
        let success = await blockingManager.startBlocking(
            habitId: habitId,
            payloads: payloads,
            duration: duration
        )
        
        if success {
            activeHabitBlocks.insert(habitId)
            // Note: In this direct path, we don't have habit name/emoji for ShieldContextStore
            // but we maintain the activeHabitBlocks set.
        }
        
        return success
    }

    /// Starts app blocking for a habit if it meets criteria:
    /// - Type is timer or schedule (not track)
    /// - Has app blocks configured
    /// - Parameters:
    ///   - habit: The habit instance being started
    ///   - duration: Optional duration (for timer habits)
    /// - Returns: True if blocking started (or was skipped appropriately)
    @discardableResult
    func startBlockingIfNeeded(
        for habit: HabitInstance,
        duration: TimeInterval? = nil
    ) async -> Bool {
        // Only block for timer and schedule habits
        guard habit.type == .timer || habit.type == .schedule else { return true }
        
        // Fetch habit-level blocks
        let payloads: [HabitBlockPayload]
        do {
            payloads = try await blockConfigService.fetchBlocks(for: habit.id)
        } catch {
            #if DEBUG
            print("⚠️ [HabitBlockingService] Failed to fetch blocks: \(error)")
            #endif
            return true // Don't fail the habit start
        }
        
        // Skip if no apps configured
        guard !payloads.isEmpty else { return true }
        
        // Calculate duration for timer habits
        var blockDuration = duration
        
        if habit.type == .timer, blockDuration == nil {
            switch habit.progress {
            case .time(let total, let remaining):
                blockDuration = (remaining > 0 && remaining < total) ? remaining : total
            default:
                break
            }
        }
        
        let success = await blockingManager.startBlocking(
            habitId: habit.id,
            payloads: payloads,
            duration: blockDuration
        )
        
        if success {
            activeHabitBlocks.insert(habit.id)
            shieldRepository.setActiveHabit(id: habit.id, name: habit.name, emoji: habit.emoji)
            
            // Persist timer state for cold launch recovery
            if habit.type == .timer, let blockDuration = blockDuration {
                let appTokens = payloads
                    .filter { $0.itemType == .app }
                    .flatMap(\.identifiers)
                let categoryTokens = payloads
                    .filter { $0.itemType == .category }
                    .flatMap(\.identifiers)
                let startAt = habit.startAt ?? Date()
                var totalDuration: Int
                if case .time(let total, _) = habit.progress {
                    totalDuration = Int(total)
                } else {
                    totalDuration = Int(blockDuration + Date().timeIntervalSince(startAt))
                }
                
                let persistedTimer = PersistedTimer(
                    habitId: habit.id.supabaseString,
                    habitName: habit.name,
                    habitEmoji: habit.emoji,
                    startAt: startAt,
                    durationSeconds: totalDuration,
                    appTokens: appTokens,
                    categoryTokens: categoryTokens
                )
                persistedTimerRepository.save(persistedTimer)
            }
        }
        
        return success
    }
    
    /// Auto-starts blocking for schedule habits that have entered their active window.
    @discardableResult
    func autoStartBlockingForSchedule(_ habit: HabitInstance) async -> Bool {
        guard habit.type == .schedule else { return true }
        guard !isBlockingActive(for: habit.id) else { return true }
        
        var remainingDuration: TimeInterval? = nil
        if case .time(_, let remaining) = habit.progress, remaining > 0 {
            remainingDuration = remaining
        }
        
        return await startBlockingIfNeeded(for: habit, duration: remainingDuration)
    }
    
    // MARK: - Local Persistence Recovery
    
    /// Recovers active timer blocking from local persistence (fast, immediate)
    private func reconcileFromLocalPersistence() async {
        let validTimers = persistedTimerRepository.getValidActiveTimers()
        guard !validTimers.isEmpty else { return }
        
        #if DEBUG
        print("💾 [HabitBlockingService] Recovering \(validTimers.count) timer(s) from local persistence")
        #endif
        
        let now = Date()
        var recoveredCount = 0
        
        for timer in validTimers {
            guard let habitId = UUID(uuidString: timer.habitId) else { continue }
            
            // Skip if already blocking this habit
            guard !isBlockingActive(for: habitId) else { continue }
            
            let endAt = timer.startAt.addingTimeInterval(TimeInterval(timer.durationSeconds))
            let remaining = max(0, endAt.timeIntervalSince(now))
            
            let instance = HabitInstance(
                id: habitId,
                visionGroupId: nil,
                name: timer.habitName,
                emoji: timer.habitEmoji,
                type: .timer,
                startAt: timer.startAt,
                endAt: endAt,
                progress: .time(total: TimeInterval(timer.durationSeconds), remaining: remaining),
                completed: false,
                skipped: false,
                friends: [],
                hasBeenStarted: true,
                recurrenceDays: []
            )
            
            let success = await startBlockingIfNeeded(for: instance, duration: remaining)
            if success { recoveredCount += 1 }
        }
        
        #if DEBUG
        if recoveredCount > 0 {
            print("💾 [HabitBlockingService] Recovered \(recoveredCount) timer block(s)")
        }
        #endif
    }

    /// Re-applies blocking for active timer habits after cold launch.
    /// This is CRITICAL for maintaining blocking when app is killed and relaunched.
    /// Uses two recovery methods:
    /// 1. Local persistence (fast, always available)
    /// 2. Database query (authoritative, slower)
    func reconcileActiveTimerBlocks() async {
            // ⛔ Prevent concurrent/repeated reconciliation
            guard !isReconciling else { return }
            guard !hasReconciledThisLaunch else { return }
            
            isReconciling = true
            defer {
                isReconciling = false
                hasReconciledThisLaunch = true
            }
            
            // ✅ STEP 1: Try local persistence FIRST (fast recovery)
            await reconcileFromLocalPersistence()
            
            // ✅ STEP 2: Then verify/sync with database (authoritative)
            guard let userId = sessionProvider.getCurrentSession()?.userId else { return }
            
            // Calculate today's day_key to filter only current occurrences
            let todayKey = Date().tv_dayKey(timeZone: nil)
            
            do {
                async let habitsTask = habitRepository.fetchHabits(userId: userId)
                async let occsTask = habitRepository.fetchHabitOccurrences(userId: userId, fromDayKey: todayKey, toDayKey: todayKey)
                
                let (habits, occs) = try await (habitsTask, occsTask)
                let habitMap = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })
                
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
                var firstReconciledHabit: (name: String, emoji: String)? = nil
                
                for (occ, habit) in activePairs {
                    guard let startAt = occ.startAt else { continue }
                    
                    // Habit is already full, no need to fetch
                    let durationSeconds = habit.timer?.durationSeconds ?? 0
                    
                    guard durationSeconds > 0 else {
                        #if DEBUG
                        print("   ⏭️ Skipping \(habit.title): no duration")
                        #endif
                        continue
                    }
                    
                    // Skip completed/skipped habits
                    if let progress = occ.progress,
                       progress.completed || progress.isSkipped {
                        #if DEBUG
                        print("   ⏭️ Skipping \(habit.title): completed/skipped")
                        #endif
                        continue
                    }
                    
                    // Skip paused habits
                    let breakReader = HabitBreakStateReader(shieldRepository: shieldRepository)
                    if breakReader.breakStartTime(habitId: occ.habitId) != nil {
                        #if DEBUG
                        print("   ⏭️ Skipping \(habit.title): paused")
                        #endif
                        continue
                    }
                    
                    let endAt = startAt.addingTimeInterval(TimeInterval(durationSeconds))
                    guard endAt > now else {
                        #if DEBUG
                        print("   ⏭️ Skipping \(habit.title): already expired (ended \(Int(now.timeIntervalSince(endAt)))s ago)")
                        #endif
                        continue
                    }
                    
                    let remaining = max(0, endAt.timeIntervalSince(now))
                    let habitName = habit.title
                    let habitEmoji = habit.emoji
                    
                    #if DEBUG
                    print("   🔒 RECONCILING: \(habitName)")
                    print("      Started: \(startAt)")
                    print("      Duration: \(durationSeconds)s")
                    print("      Ends: \(endAt)")
                    print("      Remaining: \(Int(remaining))s")
                    #endif
                    
                    let instance = HabitInstance(
                        id: occ.habitId,
                        visionGroupId: nil,
                        name: habitName,
                        emoji: habitEmoji,
                        type: .timer,
                        startAt: startAt,
                        endAt: endAt,
                        progress: .time(total: TimeInterval(durationSeconds), remaining: remaining),
                        completed: false,
                        skipped: false,
                        friends: [],
                        hasBeenStarted: true,
                        recurrenceDays: []
                    )
                    
                    let success = await startBlockingIfNeeded(for: instance, duration: remaining)
                    if success {
                        reconciledCount += 1
                        if firstReconciledHabit == nil {
                            firstReconciledHabit = (name: habitName, emoji: habitEmoji)
                        }
                    }
                }
                
                // ✅ Ensure shield context is set after reconciliation
                if let first = firstReconciledHabit {
                    shieldRepository.setActiveHabit(first.name, emoji: first.emoji)
                }
                
                #if DEBUG
                print("✅ [HabitBlockingService] ========================================")
                print("✅ [HabitBlockingService] RECONCILIATION COMPLETE")
                print("✅ [HabitBlockingService] Reconciled: \(reconciledCount) timer block(s)")
                print("✅ [HabitBlockingService] Active sessions now: \(blockingManager.activeSessionCount)")
                print("✅ [HabitBlockingService] isBlocking now: \(blockingManager.isBlocking)")
                print("✅ [HabitBlockingService] ========================================")
                #endif
            } catch {
                #if DEBUG
                print("❌ [HabitBlockingService] reconcileActiveTimerBlocks FAILED: \(error)")
                #endif
            }
        }        
    /// Stops app blocking for a habit when it completes or is stopped.
    func stopBlocking(for habitId: UUID) {
        #if DEBUG
        print("🔓 [HabitBlockingService] Stopping blocking for habit \(habitId)")
        #endif
        
        // Always attempt to stop blocking via the manager
        // (handles cold-launch case where activeHabitBlocks is empty but shields are applied)
        blockingManager.stopBlocking(habitId: habitId)
        activeHabitBlocks.remove(habitId)
        
        // ✅ Remove persisted timer state
        persistedTimerRepository.remove(habitId: habitId)
        
        // Clear shield context when no more active blocks
        if activeHabitBlocks.isEmpty && !blockingManager.isBlocking {
            shieldRepository.clearContext()
        }
    }
    
    /// Checks if blocking is currently active for a habit
    func isBlockingActive(for habitId: UUID) -> Bool {
        activeHabitBlocks.contains(habitId)
    }
    
    /// Returns the authorization status of the blocking manager
    var authorizationStatus: AppBlockingManager.AuthorizationStatus {
        blockingManager.authorizationStatus
    }
    
    /// Requests authorization proactively (e.g., from settings)
    func requestAuthorization() async -> Bool {
        await blockingManager.requestAuthorization()
    }
}

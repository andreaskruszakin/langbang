import Foundation

@MainActor
extension HabitDetailViewModel {
    // MARK: - Actions
    
    private struct UIStateSnapshot {
        let isCompleted: Bool
        let isSkipped: Bool
        let isActive: Bool
        let progressFraction: Double
        let countdownText: String
        let windowStart: String
        let windowEnd: String
        let currentInstance: HabitInstance?
    }

    private func snapshotState() -> UIStateSnapshot {
        UIStateSnapshot(
            isCompleted: isCompleted,
            isSkipped: isSkipped,
            isActive: isActive,
            progressFraction: progressFraction,
            countdownText: countdownText,
            windowStart: windowStart,
            windowEnd: windowEnd,
            currentInstance: currentInstance
        )
    }
    
    private func restore(_ snapshot: UIStateSnapshot) {
        isCompleted = snapshot.isCompleted
        isSkipped = snapshot.isSkipped
        isActive = snapshot.isActive
        progressFraction = snapshot.progressFraction
        countdownText = snapshot.countdownText
        windowStart = snapshot.windowStart
        windowEnd = snapshot.windowEnd
        currentInstance = snapshot.currentInstance
        updateSummaryText()
    }
    
    private func applyOptimisticStart() {
        isActive = true
        isCompleted = false
        countdownText = "Starting..."
        updateSummaryText()
    }
    
    private func applyOptimisticComplete() {
        isCompleted = true
        isActive = false
        progressFraction = 1.0
        countdownText = "Completed"
        if var instance = currentInstance {
            instance.completed = true
            currentInstance = instance
        }
        updateSummaryText()
    }
    
    private func applyOptimisticUndo() {
        isCompleted = false
        isSkipped = false
        isActive = false
        if let instance = currentInstance {
            recalcProgress(from: instance)
        } else {
            progressFraction = 0
            countdownText = "Today"
        }
        updateSummaryText()
    }
    
    private func recalcProgress(from instance: HabitInstance) {
        switch instance.progress {
        case .reps(let done, let total):
            progressFraction = total > 0 ? Double(done) / Double(total) : 0
            windowStart = total > 1 ? "\(done)" : ""
            windowEnd = total > 1 ? "\(total)" : ""
            countdownText = instance.completed ? "Completed" : (total > 1 ? "\(done) of \(total)" : "Today")
        case .time(let total, let remaining):
            let elapsed = total - remaining
            progressFraction = total > 0 ? elapsed / total : 0
            countdownText = instance.completed ? "Completed" : (remaining > 0 ? "Ends in \(Self.hms(Int(remaining)))" : "Today")
        }
    }

    func start() {
        guard !isMutating else { return }
        isMutating = true
        #if DEBUG
        print("🚀 [HabitDetailVM] start() called for habit \(habitId)")
        #endif
        let snapshot = snapshotState()
        applyOptimisticStart()
        Task {
            do {
                // CAS disabled for now due to timestamp precision issues
                try await feedService.start(habitId: habitId, date: date, ifUnchangedSince: nil)
                // Start app blocking for timer/schedule habits with vision apps
                if let instance = currentInstance {
                    await HabitBlockingService.shared.startBlockingIfNeeded(for: instance)
                }
                // Notify list to refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
                await loadProgressSnapshot()
                await refreshStreakCount()
            } catch ServiceError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] start() failed: \(error.localizedDescription)")
                #endif
                restore(snapshot)
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }

    func complete() {
        guard !isMutating else { return }
        isMutating = true
        let snapshot = snapshotState()
        applyOptimisticComplete()
        // Invalidate stats cache so fresh values are fetched
        invalidateStatsCache()
        Task {
            do {
                // CAS disabled for now due to timestamp precision issues
                _ = try await feedService.complete(habitId: habitId, date: date, ifUnchangedSince: nil)
                // Stop app blocking when habit completes
                HabitBlockingService.shared.stopBlocking(for: habitId)
                // After complete, refresh progress and stats
                await loadProgressSnapshot()
                await refreshStreakCount()
                await refreshHabitStats()
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } catch ServiceError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] complete() failed: \(error.localizedDescription)")
                #endif
                restore(snapshot)
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }

    func undo() {
        guard !isMutating else { return }
        isMutating = true
        let snapshot = snapshotState()
        applyOptimisticUndo()
        // Invalidate stats cache so fresh values are fetched
        invalidateStatsCache()
        Task {
            do {
                // CAS disabled for now due to timestamp precision issues
                try await feedService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
                await loadProgressSnapshot()
                await refreshStreakCount()
                await refreshHabitStats()
                // Notify HabitsViewModel to refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } catch ServiceError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] Undo failed: \(error.localizedDescription)")
                #endif
                restore(snapshot)
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }

    func secondaryAction() { /* pause/break/add-progress */ }

    /// Skip today - marks the habit as skipped (no momentum change)
    func skip() {
        guard !isMutating else { return }
        isMutating = true
        
        // Stop blocking if active
        HabitBlockingService.shared.stopBlocking(for: habitId)
        
        Task { @MainActor in
            do {
                // Mark as skipped in database
                try await feedService.skip(habitId: habitId, on: date)
                
                // Update local state
                isSkipped = true
                isCompleted = false // Ensure not marked as completed
                
                // Note: Skipping does NOT affect momentum (no +1 or -1)
                // Don't call refreshHabitStats() since momentum shouldn't change
                
            } catch {
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }
    
    /// Update track habit progress to a specific value (called from draggable slider)
    func updateTrackProgress(to newValue: Int) {
        guard kind == .track, !isMutating else { return }
        
        let total = max(trackGoalValue, 1)
        let clampedValue = max(0, min(newValue, total))
        let ratio = Double(clampedValue) / Double(total)
        let isComplete = clampedValue >= total
        
        #if DEBUG
        print("📊 [HabitDetailVM] updateTrackProgress: \(clampedValue)/\(total), ratio=\(ratio)")
        #endif
        
        // Optimistic UI update
        progressFraction = ratio
        windowStart = "\(clampedValue)"
        windowEnd = "\(total)"
        isCompleted = isComplete
        
        // Also update currentInstance so loadProgressSnapshot doesn't override with stale data
        if var instance = currentInstance {
            instance.progress = .reps(done: clampedValue, total: total)
            instance.completed = isComplete
            currentInstance = instance
        }
        
        // Immediately notify HabitsView with progress update for optimistic UI
        let progressPayload = HabitProgressUpdatePayload(
            habitId: habitId,
            progress: .reps(done: clampedValue, total: total),
            completed: isComplete
        )
        #if DEBUG
        print("📤 [HabitDetailVM] Posting habitProgressUpdated: \(habitId), \(clampedValue)/\(total)")
        #endif
        NotificationCenter.default.post(name: .habitProgressUpdated, object: progressPayload)
        
        // Update via setTrackProgress (handles completion automatically when ratio >= 1)
        isMutating = true
        Task {
            do {
                try await feedService.setTrackProgress(
                    habitId: habitId,
                    date: date,
                    ratio: ratio
                )
                
                // Small delay to let backend write propagate before re-fetching
                try? await Task.sleep(nanoseconds: 200_000_000) // 200ms
                
                await loadProgressSnapshot()
                await refreshHabitStats()
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] updateTrackProgress failed: \(error.localizedDescription)")
                #endif
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }

    func refreshStreakCount() async {
        streakCount = await statsService.refreshDayStreak(asOf: date)
    }
    
    func refreshHabitStats() async {
        let cache = HabitStatsCache.shared
        
        // 1. Try loading from cache first for instant display
        if let cached = cache.load(habitId: habitId) {
            momentumCount = cached.momentum
            completionsCount = cached.completions
        }
        
        // 2. Fetch fresh values from server
        do {
            async let momentumTask = dataService.loadMomentum(habitId: habitId)
            async let completionsTask = dataService.loadCompletionsCount(habitId: habitId)
            
            let (momentum, completions) = try await (momentumTask, completionsTask)
            momentumCount = momentum
            completionsCount = completions
            
            // 3. Update cache with fresh values
            cache.save(habitId: habitId, momentum: momentum, completions: completions)
            
            #if DEBUG
            print("📊 [HabitDetailVM] Stats loaded: momentum=\(momentum), completions=\(completions)")
            #endif
        } catch {
            #if DEBUG
            print("❌ [HabitDetailVM] Failed to load stats: \(error.localizedDescription)")
            #endif
            // Non-critical, keep cached values if available
        }
    }
    
    /// Invalidate stats cache when habit is completed/updated
    func invalidateStatsCache() {
        HabitStatsCache.shared.invalidate(habitId: habitId)
    }
    
    // MARK: - Break/Pause Actions
    
    /// Take a break - pauses the habit and stops app blocking
    func takeBreak() {
        guard !isPaused else { return }
        
        isPaused = true
        breakStartTime = Date()
        breakDuration = 0
        
        // Stop app blocking during break
        HabitBlockingService.shared.stopBlocking(for: habitId)
        
        #if DEBUG
        print("⏸️ [HabitDetailVM] Break started for \(title)")
        #endif
    }
    
    /// Resume from break - continues the habit and restarts app blocking
    func resumeFromBreak() {
        guard isPaused else { return }
        
        isPaused = false
        breakStartTime = nil
        breakDuration = 0
        
        // Restart app blocking
        if let instance = currentInstance {
            Task {
                await HabitBlockingService.shared.startBlockingIfNeeded(for: instance)
            }
        }
        
        #if DEBUG
        print("▶️ [HabitDetailVM] Break ended, resuming \(title)")
        #endif
    }
    
    /// Update break duration (called from ticker)
    func updateBreakDuration() {
        guard isPaused, let startTime = breakStartTime else { return }
        breakDuration = Date().timeIntervalSince(startTime)
    }
    
    /// Reset the habit - resets timer progress and decreases momentum by 1
    func reset() {
        guard !isMutating else { return }
        isMutating = true
        
        // If on break, end the break first
        if isPaused {
            isPaused = false
            breakStartTime = nil
            breakDuration = 0
        }
        
        // Stop blocking
        HabitBlockingService.shared.stopBlocking(for: habitId)
        
        Task {
            do {
                // Uncomplete the habit (resets progress)
                try await feedService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
                
                // Refresh data
                await loadProgressSnapshot()
                
                // Invalidate stats cache (momentum will decrease on next calculation)
                invalidateStatsCache()
                await refreshHabitStats()
                
                // Notify HabitsViewModel
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
                
                #if DEBUG
                print("🔄 [HabitDetailVM] Reset habit: \(title)")
                #endif
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] Reset failed: \(error.localizedDescription)")
                #endif
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }
}

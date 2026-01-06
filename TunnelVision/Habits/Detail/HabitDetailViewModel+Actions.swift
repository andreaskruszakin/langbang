import Foundation

// MARK: - Core Actions Extension

/// Extension containing core habit actions: start, complete, undo, skip
@MainActor
extension HabitDetailViewModel {
    
    // MARK: - UI State Snapshot
    
    struct UIStateSnapshot {
        let isCompleted: Bool
        let isSkipped: Bool
        let isActive: Bool
        let progressFraction: Double
        let countdownText: String
        let windowStart: String
        let windowEnd: String
        let currentInstance: HabitInstance?
    }
    
    func snapshotState() -> UIStateSnapshot {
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
    
    func restore(_ snapshot: UIStateSnapshot) {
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
    
    // MARK: - Optimistic Updates
    
    func applyOptimisticStart() {
        isActive = true
        isCompleted = false
        progressFraction = 0  // Reset progress to 0 on fresh start
        countdownText = "Starting..."
        if var instance = currentInstance {
            instance.hasBeenStarted = true
            if kind == .schedule {
                if instance.startAt == nil { instance.startAt = Date() }
            } else {
                instance.startAt = Date()
            }
            // Reset progress to full remaining time for timer habits
            if case .time(let total, _) = instance.progress {
                instance.progress = .time(total: total, remaining: total)
            }
            currentInstance = instance
        }
        updateSummaryText()
    }
    
    func applyOptimisticComplete() {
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
    
    func applyOptimisticUndo() {
        isCompleted = false
        isSkipped = false
        isActive = false
        
        // For track habits, decrement progress by 1
        if case .track = kind, var instance = currentInstance {
            if case .reps(let done, let total) = instance.progress {
                let newDone = max(0, done - 1)
                instance.progress = .reps(done: newDone, total: total)
                currentInstance = instance
                progressFraction = total > 0 ? Double(newDone) / Double(total) : 0
                windowStart = total > 1 ? "\(newDone)" : ""
                windowEnd = total > 1 ? "\(total)" : ""
                countdownText = total > 1 ? "\(newDone) of \(total)" : "Today"
            }
        } else if case .schedule = kind, var instance = currentInstance {
            // For schedule habits, reset to 0% progress (will use timer mode after reset)
            progressFraction = 0
            instance.hasBeenStarted = false
            instance.completed = false
            if case .time(let total, _) = instance.progress {
                instance.progress = .time(total: total, remaining: total)
            }
            currentInstance = instance
            countdownText = "Ready"
        } else if case .timer = kind, var instance = currentInstance {
            // For timer habits, reset to 0% progress
            progressFraction = 0
            instance.hasBeenStarted = false
            instance.completed = false
            if case .time(let total, _) = instance.progress {
                instance.progress = .time(total: total, remaining: total)
            }
            currentInstance = instance
            countdownText = "Ready"
        } else if let instance = currentInstance {
            recalcProgress(from: instance)
        } else {
            progressFraction = 0
            countdownText = "Today"
        }
        updateSummaryText()
    }
    
    // MARK: - Start
    
    /// Start the habit
    func start() {
        guard !isMutating else { return }
        isMutating = true
        
        #if DEBUG
        print("🚀 [HabitDetailVM] start() called for habit \(habitId)")
        #endif
        
        let dayKey = DayKeyUtils.dayKey(date)
        // Only clear auto-start prevention, NOT the reset tracker
        // HabitResetStateTracker must persist so timer mode is used for late starts
        HabitScheduleAutoStartService.shared.clearResetMark(habitId: habitId, dayKey: dayKey)
        // Note: Do NOT clear HabitResetStateTracker here - it's needed for timer mode UI
        
        let snapshot = snapshotState()
        applyOptimisticStart()
        
        Task {
            do {
                try await feedService.start(habitId: habitId, date: date, ifUnchangedSince: nil)
                if let instance = currentInstance {
                    await HabitBlockingService.shared.startBlockingIfNeeded(for: instance)
                }
                // Note: Don't post .habitUpdated here - it would trigger applyOptimisticToggle
                // which incorrectly assumes "updated = completed". The list view will update
                // via realtime or when navigating back. Posting .habitStarted instead for
                // proper list handling.
                NotificationCenter.default.post(name: .habitStarted, object: habitId)
                // Don't reload progress after start - optimistic state is authoritative
                // Reloading would fetch stale server data and reset our fresh start state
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
    
    // MARK: - Complete
    
    /// Complete the habit
    func complete() {
        guard !isMutating else { return }
        isMutating = true
        
        let snapshot = snapshotState()
        applyOptimisticComplete()
        invalidateStatsCache()
        
        Task {
            do {
                _ = try await feedService.complete(habitId: habitId, date: date, ifUnchangedSince: nil)
                HabitBlockingService.shared.stopBlocking(for: habitId)
                await loadProgressSnapshot()
                await refreshStreakCount()
                await refreshHabitStats()
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
                
                // Trigger Early Member offer check on first habit completion
                await MainActor.run {
                    GiftCardOfferManager.shared.onFirstHabitCompleted()
                }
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
    
    // MARK: - Undo
    
    /// Undo the habit completion or skip
    func undo() {
        guard !isMutating else { return }
        isMutating = true
        
        let snapshot = snapshotState()
        
        // Calculate new ratio for track habits
        var newTrackRatio: Double? = nil
        if case .track = kind, let instance = currentInstance {
            if case .reps(let done, let total) = instance.progress, total > 0 {
                let newDone = max(0, done - 1)
                newTrackRatio = Double(newDone) / Double(total)
            }
        }
        
        applyOptimisticUndo()
        invalidateStatsCache()
        
        // For scheduled habits, mark as reset so next start uses timer mode
        // Also mark in auto-start service to prevent auto-completion
        if kind == .schedule {
            let dayKey = DayKeyUtils.dayKey(date)
            HabitResetStateTracker.markAsReset(habitId: habitId, dayKey: dayKey)
            HabitScheduleAutoStartService.shared.markAsReset(habitId: habitId, dayKey: dayKey)
        }
        
        NotificationCenter.default.post(name: .habitUndone, object: habitId)
        
        Task {
            do {
                if let ratio = newTrackRatio {
                    try await feedService.setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: nil)
                } else {
                    try await feedService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
                }
                // Don't reload progress after undo for schedule/timer - optimistic state is authoritative
                // Reloading might fetch stale data and re-complete the habit
                if kind == .track {
                    await loadProgressSnapshot()
                }
                await refreshStreakCount()
                await refreshHabitStats()
            } catch ServiceError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] Undo failed: \(error.localizedDescription)")
                #endif
                restore(snapshot)
                errorMessage = error.localizedDescription
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            }
            isMutating = false
        }
    }
    
    // MARK: - Skip

    /// Skip the habit for this day
    /// - Skipped days are neutral for momentum (no +1 bonus, but also no -1 penalty)
    /// - This allows users to acknowledge they intentionally didn't complete a habit
    ///   without being penalized (e.g., sick day, vacation)
    func skip() {
        guard !isMutating else { return }
        isMutating = true

        HabitBlockingService.shared.stopBlocking(for: habitId)

        isSkipped = true
        isCompleted = false
        invalidateStatsCache() // Refresh momentum since skip changes it
        NotificationCenter.default.post(name: .habitSkipped, object: habitId)

        Task { @MainActor in
            do {
                try await feedService.skip(habitId: habitId, on: date)
            } catch {
                isSkipped = false
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }
    
    // MARK: - Secondary Action
    
    /// Placeholder for secondary actions
    func secondaryAction() { }
}

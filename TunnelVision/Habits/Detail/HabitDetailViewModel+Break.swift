import Foundation

// MARK: - Break/Pause Actions Extension

/// Extension containing break/pause state management and reset functionality
@MainActor
extension HabitDetailViewModel {
    
    // MARK: - Take Break
    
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
    
    // MARK: - Resume From Break
    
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
    
    // MARK: - Update Break Duration
    
    /// Update break duration (called from ticker)
    func updateBreakDuration() {
        guard isPaused, let startTime = breakStartTime else { return }
        breakDuration = Date().timeIntervalSince(startTime)
    }
    
    // MARK: - Reset
    
    /// Reset the habit - resets progress and returns to inactive/upcoming state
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
        
        // Mark as reset to prevent auto-start and enable timer mode
        let dayKey = DayKeyUtils.dayKey(date)
        HabitScheduleAutoStartService.shared.markAsReset(habitId: habitId, dayKey: dayKey)
        
        // For scheduled habits, mark as reset so next start uses timer mode
        if kind == .schedule {
            HabitResetStateTracker.markAsReset(habitId: habitId, dayKey: dayKey)
        }
        
        // Optimistic UI update - reset to inactive state
        applyOptimisticReset()
        
        // Notify HabitsViewModel immediately for optimistic update
        NotificationCenter.default.post(name: .habitUndone, object: habitId)
        
        Task {
            do {
                try await feedService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
                
                // Invalidate cache so subsequent opens get fresh data
                let dayKey = DayKeyUtils.dayKey(date)
                cacheService?.invalidate(dayKey: dayKey)
                
                invalidateStatsCache()
                await refreshHabitStats()
                
                #if DEBUG
                print("🔄 [HabitDetailVM] Reset habit: \(title)")
                #endif
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] Reset failed: \(error.localizedDescription)")
                #endif
                errorMessage = error.localizedDescription
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            }
            isMutating = false
        }
    }
    
    // MARK: - Optimistic Reset
    
    /// Optimistically reset the UI state to inactive/upcoming
    func applyOptimisticReset() {
        isCompleted = false
        isSkipped = false
        isActive = false
        progressFraction = 0

        #if DEBUG
        print("🔄 [Reset] applyOptimisticReset called, currentInstance=\(currentInstance != nil ? "exists" : "nil"), hasBeenStarted=\(currentInstance?.hasBeenStarted ?? false)")
        #endif

        // Clear started state from current instance
        if var instance = currentInstance {
            instance.hasBeenStarted = false
            instance.completed = false
            instance.skipped = false
            
            switch kind {
            case .schedule, .timer:
                if case .time(let total, _) = instance.progress {
                    instance.progress = .time(total: total, remaining: total)
                }
            case .track:
                if case .reps(_, let total) = instance.progress {
                    instance.progress = .reps(done: 0, total: total)
                }
            }
            currentInstance = instance
            
            #if DEBUG
            print("🔄 [Reset] After assignment: hasBeenStarted=\(currentInstance?.hasBeenStarted ?? false)")
            #endif
        }
        
        updateCountdownAfterReset()
        updateSummaryText()
    }
    
    // MARK: - Update Countdown After Reset
    
    private func updateCountdownAfterReset() {
        switch kind {
        case .schedule:
            scheduleCountdown(now: Date(), fromTime: scheduleFromTime, toTime: scheduleToTime)
        case .timer:
            countdownText = "Ready"
            windowStart = "0m"
            if let instance = currentInstance, case .time(let total, _) = instance.progress {
                windowEnd = Self.prettyDuration(seconds: total)
            }
        case .track:
            if let instance = currentInstance, case .reps(_, let total) = instance.progress {
                countdownText = "0 of \(total) \(trackGoalUnitValue)"
                windowStart = "0"
                windowEnd = "\(total)"
            } else {
                countdownText = "Today"
            }
        }
    }
}

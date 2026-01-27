import Foundation

// MARK: - Break/Pause Actions Extension

/// Extension containing break/pause state management and reset functionality
@MainActor
extension HabitDetailViewModel {
    
    // MARK: - Take Break
    
    /// Take a break with specified duration - pauses the habit and stops app blocking
    /// - Parameter minutes: Break duration in minutes (1-15)
    func takeBreak(minutes: Int) {
        guard !isPaused else { return }
        
        let clampedMinutes = max(1, min(minutes, 15))
        let now = Date()
        let endTime = now.addingTimeInterval(TimeInterval(clampedMinutes * 60))
        
        isPaused = true
        breakStartTime = now
        breakEndTime = endTime
        breakDurationMinutes = clampedMinutes
        breakDuration = 0
        
        // Stop app blocking during break
        blockingCoordinator.stopBlocking(habitId: habitId)
        
        // Notify list view to update
        NotificationCenter.default.post(name: .habitBreakStateChanged, object: habitId)
        
        #if DEBUG
        print("⏸️ [HabitDetailVM] Break started for \(title) - \(clampedMinutes) min until \(endTime)")
        #endif
    }
    
    // MARK: - Resume From Break
    
    /// Resume from break - continues the habit and restarts app blocking
    func resumeFromBreak() {
        guard isPaused else { return }
        
        isPaused = false
        breakStartTime = nil
        breakEndTime = nil
        breakDuration = 0
        
        // Restart app blocking
        if let instance = currentInstance {
            Task {
                await blockingCoordinator.startBlocking(instance: instance)
            }
        }
        
        // Notify list view to update
        NotificationCenter.default.post(name: .habitBreakStateChanged, object: habitId)
        
        #if DEBUG
        print("▶️ [HabitDetailVM] Break ended, resuming \(title)")
        #endif
    }
    
    // MARK: - Update Break Duration
    
    /// Update break duration and check for auto-resume (called from ticker)
    func updateBreakDuration() {
        guard isPaused, let startTime = breakStartTime else { return }
        breakDuration = Date().timeIntervalSince(startTime)
        
        // Check if break has expired → auto-resume
        if let endTime = breakEndTime, Date() >= endTime {
            #if DEBUG
            print("⏰ [HabitDetailVM] Break expired, auto-resuming \(title)")
            #endif
            resumeFromBreak()
        }
    }
    
    /// Check if break has expired (call on appear)
    func checkBreakExpiration() {
        guard isPaused, let endTime = breakEndTime, Date() >= endTime else { return }
        #if DEBUG
        print("⏰ [HabitDetailVM] Break expired on appear, auto-resuming \(title)")
        #endif
        resumeFromBreak()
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
            breakEndTime = nil
            breakDuration = 0
        }
        
        // Stop blocking
        blockingCoordinator.stopBlocking(habitId: habitId)
        
        // Mark as reset to prevent auto-start and enable timer mode
        let dayKey = DayKeyUtils.dayKey(date)
        autoStartService.markAsReset(habitId: habitId, dayKey: dayKey)
        
        // For scheduled and timer habits, mark as reset so stale server data is ignored
        if kind == .schedule || kind == .timer {
            shieldRepository.markAsReset(habitId: habitId, dayKey: dayKey)
        }
        
        // Optimistic UI update - reset to inactive state
        applyOptimisticReset()
        
        // Notify HabitsViewModel immediately for optimistic update
        NotificationCenter.default.post(name: .habitUndone, object: habitId)
        
        Task {
            do {
                try await feedService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil as Date?)
                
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
                    let updatedProgress = HabitProgress.time(total: total, remaining: total)
                    currentInstance = HabitInstance(
                        id: instance.id,
                        visionGroupId: instance.visionGroupId,
                        name: instance.name,
                        emoji: instance.emoji,
                        type: instance.type,
                        startAt: nil,
                        endAt: nil,
                        progress: updatedProgress,
                        completed: false,
                        skipped: false,
                        friends: instance.friends,
                        hasBeenStarted: false,
                        recurrenceDays: instance.recurrenceDays,
                        trackGoalUnit: instance.trackGoalUnit,
                        occurrenceUpdatedAt: instance.occurrenceUpdatedAt,
                        progressUpdatedAt: instance.progressUpdatedAt
                    )
                } else {
                    instance.startAt = nil
                    currentInstance = instance
                }
            case .track:
                if case .reps(_, let total) = instance.progress {
                    instance.progress = .reps(done: 0, total: total)
                }
                currentInstance = instance
            }
            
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
            isActive = false
            windowStart = "0m"
            if let instance = currentInstance, case .time(let total, _) = instance.progress {
                windowEnd = TimeFormatters.prettyHM(total)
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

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

    // MARK: - Optimistic Notifications
    
    private func postOptimisticCompletionUpdate() {
        guard let progress = completionProgress else { return }
        let payload = HabitProgressUpdatePayloadNotification(
            habitId: habitId,
            progress: progress,
            completed: true
        )
        NotificationCenter.default.post(name: .habitProgressUpdated, object: payload)
    }
    
    private var completionProgress: HabitProgress? {
        guard let instance = currentInstance else { return nil }
        switch instance.progress {
        case .reps(_, let total):
            let normalizedTotal = max(total, 1)
            return .reps(done: normalizedTotal, total: normalizedTotal)
        case .time(let total, _):
            return .time(total: total, remaining: 0)
        }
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
        } else if case .schedule = kind, let instance = currentInstance {
            // For schedule habits, fully reset to unstarted state
            // CRITICAL: Must clear startAt/endAt or schedule will show as running
            progressFraction = 0
            isActive = false
            if case .time(let total, _) = instance.progress {
                currentInstance = HabitInstance(
                    id: instance.id,
                    visionGroupId: instance.visionGroupId,
                    name: instance.name,
                    emoji: instance.emoji,
                    type: instance.type,
                    startAt: nil,  // Clear start time
                    endAt: nil,    // Clear end time
                    progress: .time(total: total, remaining: total),
                    completed: false,
                    skipped: false,
                    friends: instance.friends,
                    hasBeenStarted: false,
                    recurrenceDays: instance.recurrenceDays,
                    trackGoalUnit: instance.trackGoalUnit,
                    occurrenceUpdatedAt: instance.occurrenceUpdatedAt,
                    progressUpdatedAt: instance.progressUpdatedAt
                )
            }
            countdownText = "Ready"
        } else if case .timer = kind, let instance = currentInstance {
            // For timer habits, fully reset to unstarted state
            // CRITICAL: Must clear startAt/endAt or timer will show as running
            progressFraction = 0
            isActive = false
            if case .time(let total, _) = instance.progress {
                currentInstance = HabitInstance(
                    id: instance.id,
                    visionGroupId: instance.visionGroupId,
                    name: instance.name,
                    emoji: instance.emoji,
                    type: instance.type,
                    startAt: nil,  // Clear start time
                    endAt: nil,    // Clear end time
                    progress: .time(total: total, remaining: total),
                    completed: false,
                    skipped: false,
                    friends: instance.friends,
                    hasBeenStarted: false,
                    recurrenceDays: instance.recurrenceDays,
                    trackGoalUnit: instance.trackGoalUnit,
                    occurrenceUpdatedAt: instance.occurrenceUpdatedAt,
                    progressUpdatedAt: instance.progressUpdatedAt
                )
            }
            countdownText = "Ready"
            windowStart = "0m"
            if case .time(let total, _) = instance.progress {
                windowEnd = TimeFormatters.prettyHM(total)
            }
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
        // Clear reset tracker when starting
        // This ensures the list view won't reset the habit back to "not started"
        shieldRepository.clearReset(habitId: habitId, dayKey: dayKey)
        
        let snapshot = snapshotState()
        applyOptimisticStart()
        if let instance = currentInstance {
            Task { await systemServices.liveActivityService.startOrUpdate(for: instance) }
        }
        
        Task {
            do {
                try await feedService.start(habitId: habitId, date: date, ifUnchangedSince: nil as Date?)
                if let instance = currentInstance {
                    _ = await blockingCoordinator.startBlocking(instance: instance)
                }
                // Note: Don't post .habitUpdated here - it would trigger applyOptimisticToggle
                // which incorrectly assumes "updated = completed". The list view will update
                // via realtime or when navigating back. Posting .habitStarted instead for
                // proper list handling.
                NotificationCenter.default.post(name: .habitStarted, object: habitId)
                // Don't reload progress after start - optimistic state is authoritative
                // Reloading would fetch stale server data and reset our fresh start state
                await refreshStreakCount()
            } catch DomainError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
            } catch {
                restore(snapshot)
                errorMessage = error.localizedDescription
                await systemServices.liveActivityService.end(habitId: habitId)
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
        postOptimisticCompletionUpdate()
        Task { await systemServices.liveActivityService.end(habitId: habitId) }
        Task {
            do {
                _ = try await feedService.complete(habitId: habitId, date: date, ifUnchangedSince: nil as Date?)
                blockingCoordinator.stopBlocking(habitId: habitId)
                await loadProgressSnapshot()
                await refreshStreakCount()
                await refreshHabitStats()
                await refreshInsightCards()
                await refreshBuddyProgressSnapshot()
                refreshInsightIfNeeded(reason: .completion)
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
                
                // Track completion milestones for review prompt logic.
                #if DEBUG
                print("✅ [ReviewPrompt] HabitDetail complete success. Calling giftCardManager.onHabitCompleted() habitId=\(habitId)")
                #endif
                giftCardManager.onHabitCompleted()
            } catch DomainError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
            } catch {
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
        // For schedule/timer habits, mark as reset so stale server data is ignored
        if kind == .schedule || kind == .timer {
            let dayKey = DayKeyUtils.dayKey(date)
            shieldRepository.markAsReset(habitId: habitId, dayKey: dayKey)
        }
        
        NotificationCenter.default.post(name: .habitUndone, object: habitId)
        
        Task {
            do {
                if let ratio = newTrackRatio {
                    try await feedService.setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: nil as Date?)
                } else {
                    try await feedService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil as Date?)
                }
                // Don't reload progress after undo for schedule/timer - optimistic state is authoritative
                // Reloading might fetch stale data and re-complete the habit
                if kind == .track {
                    await loadProgressSnapshot()
                }
                await refreshStreakCount()
                await refreshHabitStats()
                await refreshInsightCards()
                await refreshBuddyProgressSnapshot()
            } catch DomainError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } catch {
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

        blockingCoordinator.stopBlocking(habitId: habitId)
        Task { await systemServices.liveActivityService.end(habitId: habitId) }

        isSkipped = true
        isCompleted = false
        NotificationCenter.default.post(name: .habitSkipped, object: habitId)

        Task { @MainActor in
            do {
                try await feedService.skip(habitId: habitId, on: date)
                await refreshHabitStats()
                await refreshInsightCards()
                await refreshBuddyProgressSnapshot()
            } catch {
                isSkipped = false
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }

    // MARK: - Disable

    /// Disable the habit for a number of days starting today.
    /// Persists a local disable window and skips today to keep momentum neutral.
    func disableForDays(_ days: Int) {
        let clampedDays = max(1, days)
        let calendar = Date.tv_calendar
        let endDate = calendar.date(byAdding: .day, value: clampedDays - 1, to: date) ?? date
        let untilDayKey = dayKeyProvider.dayKey(for: endDate, timeZone: nil)
        habitFacade.data.disableState.disable(habitId: habitId, untilDayKey: untilDayKey)

        if isSkipped {
            NotificationCenter.default.post(name: .habitUpdated, object: habitId)
        } else {
            skip()
        }
    }

    /// Disable the habit indefinitely until manually re-enabled.
    /// Persists a local disable marker and skips today to keep momentum neutral.
    func disableIndefinitely() {
        habitFacade.data.disableState.disableIndefinitely(habitId: habitId)

        if isSkipped {
            NotificationCenter.default.post(name: .habitUpdated, object: habitId)
        } else {
            skip()
        }
    }
    
    // MARK: - Secondary Action
    
    /// Placeholder for secondary actions
    func secondaryAction() { }
}

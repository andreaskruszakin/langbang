import Foundation

// MARK: - Track Progress & Stats Extension

/// Extension containing track habit progress updates and stats management
@MainActor
extension HabitDetailViewModel {
    
    // MARK: - Update Track Progress
    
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
        
        // Update currentInstance to prevent stale data override
        if var instance = currentInstance {
            instance.progress = .reps(done: clampedValue, total: total)
            instance.completed = isComplete
            currentInstance = instance
        }
        
        // Notify HabitsView for optimistic UI
        let progressPayload = HabitProgressUpdatePayloadNotification( // Was HabitProgressUpdatePayload
            habitId: habitId,
            progress: .reps(done: clampedValue, total: total),
            completed: isComplete
        )
        #if DEBUG
        print("📤 [HabitDetailVM] Posting habitProgressUpdated: \(habitId), \(clampedValue)/\(total)")
        #endif
        NotificationCenter.default.post(name: .habitProgressUpdated, object: progressPayload)
        
        // Persist to backend
        isMutating = true
        Task {
            do {
                try await feedService.setTrackProgress(habitId: habitId, date: date, ratio: ratio)
                
                // Small delay for backend propagation
                try? await Task.sleep(nanoseconds: 200_000_000)
                
                await loadProgressSnapshot()
                await refreshHabitStats()
                
                // Trigger Early Member offer check on first habit completion
                if isComplete {
                    GiftCardOfferManager.shared.onFirstHabitCompleted()
                }
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] updateTrackProgress failed: \(error.localizedDescription)")
                #endif
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }
    
    // MARK: - Refresh Streak Count
    
    /// Refresh the day streak count from the query service
    func refreshStreakCount() async {
        streakCount = await queryService.dayStreak(asOf: date)
    }
    
    // MARK: - Refresh Habit Stats
    
    /// Refresh momentum and completions count from server
    func refreshHabitStats() async {
        let cache = HabitStatsCache.shared
        let previousMomentum = momentumCount
        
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
            
            // 4. Refresh notifications on streak milestones
            await refreshNotificationsOnMilestone(previousStreak: previousMomentum, newStreak: momentum)
            
            #if DEBUG
            print("📊 [HabitDetailVM] Stats loaded: momentum=\(momentum), completions=\(completions)")
            #endif
        } catch {
            #if DEBUG
            print("❌ [HabitDetailVM] Failed to load stats: \(error.localizedDescription)")
            #endif
        }
    }
    
    /// Refresh notifications when streak hits a milestone (7, 14, 21, 30, 60, 100)
    private func refreshNotificationsOnMilestone(previousStreak: Int, newStreak: Int) async {
        let milestones = [7, 14, 21, 30, 60, 100]
        
        // Check if we just crossed a milestone
        guard milestones.contains(newStreak) && previousStreak != newStreak else { return }
        
        #if DEBUG
        print("🎯 [HabitDetailVM] Streak milestone reached: \(newStreak) days! Refreshing notifications...")
        #endif
        
        // Load habit reminder settings and reschedule with updated streak
        await refreshHabitNotifications(currentStreak: newStreak)
    }
    
    /// Refresh notification for this habit with updated context
    private func refreshHabitNotifications(currentStreak: Int) async {
        // Load reminder settings from HabitService
        let habitService = SupabaseManager.shared.habitsService
        guard let draft = try? await habitService.loadHabitForEdit(id: habitId),
              draft.reminderOn,
              let reminderTime = draft.reminderAt else {
            return
        }
        
        // Build goal text if applicable
        var goalText: String?
        if draft.type == .track, draft.goalEnabled,
           let value = draft.goalValue, let unit = draft.goalUnit {
            goalText = "\(value) \(unit)"
        }
        
        await NotificationsManager.scheduleHabitReminder(
            identifier: habitId.uuidString,
            habitName: draft.name,
            emoji: draft.emoji,
            days: draft.selectedDays,
            time: reminderTime,
            habitType: draft.type,
            currentStreak: currentStreak,
            goal: goalText,
            visionTag: draft.visionTag
        )
        
        #if DEBUG
        print("📅 [HabitDetailVM] Notifications refreshed with streak \(currentStreak)")
        #endif
    }
    
    // MARK: - Invalidate Stats Cache
    
    /// Invalidate stats cache when habit is completed/updated
    func invalidateStatsCache() {
        HabitStatsCache.shared.invalidate(habitId: habitId)
    }
    
    // MARK: - Recalculate Progress
    
    /// Recalculate progress display from an instance
    func recalcProgress(from instance: HabitInstance) {
        switch instance.progress {
        case .reps(let done, let total):
            progressFraction = total > 0 ? Double(done) / Double(total) : 0
            windowStart = total > 1 ? "\(done)" : ""
            windowEnd = total > 1 ? "\(total)" : ""
            countdownText = instance.completed ? "Completed" : (total > 1 ? "\(done) of \(total)" : "Today")
        case .time(let total, let remaining):
            let elapsed = total - remaining
            progressFraction = total > 0 ? elapsed / total : 0
            countdownText = instance.completed ? "Completed" : (remaining > 0 ? "Ends in \(TimeFormatters.hms(Int(remaining)))" : "Today")
        }
    }
}

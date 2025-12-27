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
        let progressPayload = HabitProgressUpdatePayload(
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
    
    /// Refresh the day streak count from the stats service
    func refreshStreakCount() async {
        streakCount = await statsService.refreshDayStreak(asOf: date)
    }
    
    // MARK: - Refresh Habit Stats
    
    /// Refresh momentum and completions count from server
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
        }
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
            countdownText = instance.completed ? "Completed" : (remaining > 0 ? "Ends in \(Self.hms(Int(remaining)))" : "Today")
        }
    }
}

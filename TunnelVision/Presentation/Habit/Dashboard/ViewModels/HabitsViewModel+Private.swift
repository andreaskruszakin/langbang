import Foundation
import SwiftUI

@MainActor
extension HabitsViewModel {
    // MARK: - Optimistic Updates

    /// Instantly toggle a habit between completed/non-completed in local state.
    /// This provides immediate visual feedback before the server sync completes.
    func applyOptimisticToggle(habitId: UUID, updateProgressStore: Bool = true) {
        // Find the habit in any list
        if let idx = completedItems.firstIndex(where: { $0.id == habitId }) {
            // Was completed → move to now (undo)
            var habit = completedItems.remove(at: idx)
            habit.completed = false
            nowItems.append(habit) // keep insertion order; no resort
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
        if let idx = nowItems.firstIndex(where: { $0.id == habitId }) {
            // Was in now → move to completed (complete)
            var habit = nowItems.remove(at: idx)
            habit.completed = true
            
            // For track habits, set progress to max when completing
            if habit.type == .track {
                if case .reps(_, let total) = habit.progress {
                    habit.progress = .reps(done: total, total: total)
                }
            }
            
            completedItems.append(habit) // keep insertion order; no resort
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
        if let idx = upcomingItems.firstIndex(where: { $0.id == habitId }) {
            // Check if this is a past day - if so, complete directly (no intermediate active state)
            let isPastDay = !Calendar.current.isDateInToday(selectedDate) &&
                            selectedDate < Calendar.current.startOfDay(for: Date())
            
            var habit = upcomingItems.remove(at: idx)
            
            if isPastDay {
                // ✅ Past habits go directly to completed - no intermediate "now" state
                habit.completed = true
                // For track habits, set progress to max when completing
                if habit.type == .track {
                    if case .reps(_, let total) = habit.progress {
                        habit.progress = .reps(done: total, total: total)
                    }
                }
                completedItems.append(habit)
            } else {
                // Today's upcoming → move to now (start)
                nowItems.append(habit)
            }
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
    }

    /// Optimistic update for starting a habit (play button).
    /// Moves from upcoming to the bottom of now list.
    func applyOptimisticStart(habitId: UUID, updateProgressStore: Bool = true) {
        let now = Date()
        if let idx = upcomingItems.firstIndex(where: { $0.id == habitId }) {
            var habit = upcomingItems.remove(at: idx)
            // Mark as started
            habit.hasBeenStarted = true
            if habit.type == .schedule {
                // Preserve scheduled start for schedule habits when available.
                if habit.startAt == nil { habit.startAt = now }
            } else {
                habit.startAt = now
            }
            // Append to end - newest starts at bottom
            nowItems.append(habit)
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
        
        if let idx = nowItems.firstIndex(where: { $0.id == habitId }) {
            var habit = nowItems[idx]
            habit.hasBeenStarted = true
            if habit.type == .schedule {
                if habit.startAt == nil { habit.startAt = now }
            } else {
                habit.startAt = now
            }
            nowItems[idx] = habit
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
        }
    }
    
    /// Optimistic update for completing a habit directly.
    /// Always moves to completed section - no intermediate "now" state.
    /// Use this for past habits or explicit complete actions.
    func applyOptimisticComplete(habitId: UUID, updateProgressStore: Bool = true) {
        // Check nowItems
        if let idx = nowItems.firstIndex(where: { $0.id == habitId }) {
            var habit = nowItems.remove(at: idx)
            habit.completed = true
            if habit.type == .track {
                if case .reps(_, let total) = habit.progress {
                    habit.progress = .reps(done: total, total: total)
                }
            }
            completedItems.append(habit)
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
        
        // Check upcomingItems - directly complete without going through "now"
        if let idx = upcomingItems.firstIndex(where: { $0.id == habitId }) {
            var habit = upcomingItems.remove(at: idx)
            habit.completed = true
            if habit.type == .track {
                if case .reps(_, let total) = habit.progress {
                    habit.progress = .reps(done: total, total: total)
                }
            }
            completedItems.append(habit)
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
        
        // Check skippedItems - can complete skipped habits
        if let idx = skippedItems.firstIndex(where: { $0.id == habitId }) {
            var habit = skippedItems.remove(at: idx)
            habit.completed = true
            habit.skipped = false
            if habit.type == .track {
                if case .reps(_, let total) = habit.progress {
                    habit.progress = .reps(done: total, total: total)
                }
            }
            completedItems.append(habit)
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
        
        // Already completed - no action needed
        if completedItems.contains(where: { $0.id == habitId }) {
            return
        }
        
        #if DEBUG
        print("⚠️ [HabitsVM] applyOptimisticComplete: habit \(habitId) not found")
        #endif
    }

    // MARK: - Progress Store

    func updateProgressStoreAfterOptimistic(updateProgressStore: Bool = true) {
        if updateProgressStore {
            let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
            let total = nowItems.count + upcomingItems.count + completedItems.count + skippedItems.count
            if total > 0 {
                let override = DayProgress(dayKey: dayKey, total: total, completed: completedItems.count)
                progressStore.upsert(override)
            }
        }
        rebuildOrderedCaches()
    }

    func rebuildOrderedCaches() {
        let allItems = nowItems + upcomingItems + completedItems + skippedItems
        let orderedAll = orderedBySavedOrExisting(allItems)
        let activeIds = Set(nowItems.map(\.id) + upcomingItems.map(\.id))
        setOrderedCaches(
            listItems: orderedAll,
            activeItems: orderedAll.filter { activeIds.contains($0.id) }
        )
        refreshMainRowSections(now: Date(), force: true)
    }
    
    /// Optimistic update for skipping a habit.
    /// Moves from now/upcoming to skipped list.
    func applyOptimisticSkip(habitId: UUID, updateProgressStore: Bool = true) {
        if let idx = nowItems.firstIndex(where: { $0.id == habitId }) {
            var habit = nowItems.remove(at: idx)
            habit.skipped = true
            skippedItems.append(habit)
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
        if let idx = upcomingItems.firstIndex(where: { $0.id == habitId }) {
            var habit = upcomingItems.remove(at: idx)
            habit.skipped = true
            skippedItems.append(habit)
            updateProgressStoreAfterOptimistic(updateProgressStore: updateProgressStore)
            return
        }
    }
    
    /// Optimistic update for undoing/resetting a habit.
    /// Moves from completed/skipped/now back to now or upcoming.
    /// For track habits from completed, decrements progress by 1.
    /// For schedule/timer habits being reset (from now), clears startAt and moves to upcoming.
    func applyOptimisticUndo(habitId: UUID) {
        // Check completed items
        if let idx = completedItems.firstIndex(where: { $0.id == habitId }) {
            var habit = completedItems.remove(at: idx)
            habit.completed = false
            habit.skipped = false
            
            // For track habits, decrement progress by 1
            if habit.type == .track {
                if case .reps(let done, let total) = habit.progress {
                    let newDone = max(0, done - 1)
                    habit.progress = .reps(done: newDone, total: total)
                }
            }
            
            // For schedule/timer, fully reset start/end state
            if habit.type == .schedule || habit.type == .timer {
                habit = resetTimedHabit(habit)
            }
            
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                // Schedule/timer habits go to upcoming if not started
                if (habit.type == .schedule || habit.type == .timer) && !habit.hasBeenStarted {
                    upcomingItems.append(habit)
                } else {
                    nowItems.append(habit)
                }
            }
            updateProgressStoreAfterOptimistic()
            return
        }
        
        // Check skipped items
        if let idx = skippedItems.firstIndex(where: { $0.id == habitId }) {
            var habit = skippedItems.remove(at: idx)
            habit.completed = false
            habit.skipped = false
            if habit.type == .schedule || habit.type == .timer {
                habit = resetTimedHabit(habit)
            }
            
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                // Schedule/timer habits go to upcoming if not started
                if (habit.type == .schedule || habit.type == .timer) && !habit.hasBeenStarted {
                    upcomingItems.append(habit)
                } else {
                    nowItems.append(habit)
                }
            }
            updateProgressStoreAfterOptimistic()
            return
        }
        
        // Check nowItems (for reset of active schedule/timer habits)
        if let idx = nowItems.firstIndex(where: { $0.id == habitId }) {
            var habit = nowItems[idx]
            
            // For schedule/timer habits being reset, clear start/end and move to upcoming
            if habit.type == .schedule || habit.type == .timer {
                habit = resetTimedHabit(habit)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                    nowItems.remove(at: idx)
                    upcomingItems.append(habit)
                }
                updateProgressStoreAfterOptimistic()
                return
            }
            
            // Update in place if staying in nowItems (track habits)
            nowItems[idx] = habit
            updateProgressStoreAfterOptimistic()
        }
    }
    
    /// Get the scheduled start time for a schedule habit based on recurrence data.
    /// Returns nil if unable to determine.
    private func getScheduledStartTime(for habit: HabitInstance) -> Date? {
        // For schedule habits, the startAt in the instance represents the scheduled start
        // when the habit hasn't been manually started yet. We need to check schedule metadata.
        // This is a simplified check - the actual schedule times are in the database.
        // For now, return nil and let the view model handle precise scheduling.
        return nil
    }
    
    /// Optimistic update for track habit progress.
    /// Updates progress value in-place without moving the item.
    func applyOptimisticProgressUpdate(habitId: UUID, progress: HabitProgress, completed: Bool) {
        #if DEBUG
        print("🔄 [HabitsVM] applyOptimisticProgressUpdate: \(habitId), progress=\(progress), completed=\(completed)")
        #endif
        
        // Check nowItems
        if let idx = nowItems.firstIndex(where: { $0.id == habitId }) {
            var habit = nowItems[idx]
            habit.progress = progress
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                if completed && !habit.completed {
                    // Move to completed
                    habit.completed = true
                    nowItems.remove(at: idx)
                    completedItems.append(habit)
                } else {
                    // Update in place
                    nowItems[idx] = habit
                }
            }
            updateProgressStoreAfterOptimistic()
            #if DEBUG
            print("🔄 [HabitsVM] Updated nowItems[\(idx)], new progress: \(habit.progress)")
            #endif
            return
        }
        // Check upcomingItems
        if let idx = upcomingItems.firstIndex(where: { $0.id == habitId }) {
            var habit = upcomingItems[idx]
            habit.progress = progress
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                if completed && !habit.completed {
                    habit.completed = true
                    upcomingItems.remove(at: idx)
                    completedItems.append(habit)
                } else {
                    upcomingItems[idx] = habit
                }
            }
            updateProgressStoreAfterOptimistic()
            return
        }
        // Check completedItems (for undo scenarios)
        if let idx = completedItems.firstIndex(where: { $0.id == habitId }) {
            var habit = completedItems[idx]
            habit.progress = progress
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                if !completed && habit.completed {
                    // Move back to now
                    habit.completed = false
                    completedItems.remove(at: idx)
                    nowItems.append(habit)
                } else {
                    completedItems[idx] = habit
                }
            }
            updateProgressStoreAfterOptimistic()
            return
        }
        
        #if DEBUG
        print("⚠️ [HabitsVM] applyOptimisticProgressUpdate: habit \(habitId) not found in any list")
        #endif
    }

    private func resetTimedHabit(_ habit: HabitInstance) -> HabitInstance {
        guard habit.type == .schedule || habit.type == .timer else { return habit }
        let resetProgress: HabitProgress
        if case .time(let total, _) = habit.progress {
            resetProgress = .time(total: total, remaining: total)
        } else {
            resetProgress = habit.progress
        }
        return HabitInstance(
            id: habit.id,
            visionGroupId: habit.visionGroupId,
            name: habit.name,
            emoji: habit.emoji,
            type: habit.type,
            startAt: nil,
            endAt: nil,
            progress: resetProgress,
            completed: false,
            skipped: false,
            friends: habit.friends,
            hasBeenStarted: false,
            recurrenceDays: habit.recurrenceDays,
            trackGoalUnit: habit.trackGoalUnit,
            occurrenceUpdatedAt: habit.occurrenceUpdatedAt,
            progressUpdatedAt: habit.progressUpdatedAt
        )
    }

    /// Coalesces mutation-triggered reloads to avoid rapid duplicate fetches.
    func enqueueMutationReload() {
        reloadScheduler.enqueueMutationReload { [weak self] in
            guard let self else { return }
            await self.load(force: true)
        }
    }

    func apply(bundle: HabitDayBundle, dayProgress: [DayProgress]) {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        let isDisabled: (HabitInstance) -> Bool = { habit in
            guard !habit.completed, !habit.skipped else { return false }
            return self.data.disableState.isDisabled(habitId: habit.id, dayKey: dayKey)
        }
        
        // Use centralized TimerStateResolver to reconcile server data with local reset state
        // This ensures consistent state derivation across all ViewModels
        let resolver = TimerStateResolver(shieldRepository: systemServices.shieldRepository)
        let processedNow = bundle.now.map { habit -> HabitInstance in
            guard habit.type == .timer || habit.type == .schedule else { return habit }
            
            let wasResetToday = systemServices.shieldRepository.wasResetToday(habitId: habit.id, dayKey: dayKey)
            let timerState = resolver.resolve(instance: habit, dayKey: dayKey, wasResetToday: wasResetToday)
            
            // If resolver says "ready" but server says "started", override to ready
            if case .ready = timerState, habit.hasBeenStarted {
                return resetTimedHabit(habit)
            }
            return habit
        }

        let disabledNow = processedNow.filter(isDisabled).map(markSkipped)
        let disabledUpcoming = bundle.upcoming.filter(isDisabled).map(markSkipped)
        let filteredNow = processedNow.filter { !isDisabled($0) }
        let filteredUpcoming = bundle.upcoming.filter { !isDisabled($0) }
        let mergedSkipped = mergeSkipped(existing: bundle.skipped, added: disabledNow + disabledUpcoming)
        let nowIds = Set(filteredNow.map { $0.id })
        let upcomingIds = Set(filteredUpcoming.map { $0.id })
        let completedIds = Set(bundle.completed.map { $0.id })
        let skippedIds = Set(mergedSkipped.map { $0.id })
        let orderedAll = orderedBySavedOrExisting(
            filteredNow + filteredUpcoming + bundle.completed + mergedSkipped,
            idKeyPath: \HabitInstance.id
        )

        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            nowItems = orderedAll.filter { nowIds.contains($0.id) }
            upcomingItems = orderedAll.filter { upcomingIds.contains($0.id) }
            completedItems = orderedAll.filter { completedIds.contains($0.id) }
            skippedItems = orderedAll.filter { skippedIds.contains($0.id) }
            setOrderedCaches(
                listItems: orderedAll,
                activeItems: orderedAll.filter { nowIds.contains($0.id) || upcomingIds.contains($0.id) }
            )
            progressStore.update(progresses: dayProgress)
            // Ensure the selected day's progress matches the on-screen bundle counts
            let totalForSelected = filteredNow.count + filteredUpcoming.count + bundle.completed.count + mergedSkipped.count
            if totalForSelected > 0 {
                let override = DayProgress(
                    dayKey: bundle.dateKey,
                    total: totalForSelected,
                    completed: bundle.completed.count
                )
                progressStore.upsert(override)
            }
        }
#if DEBUG
        _progressStore.logDebugSnapshot(prefix: "apply")
        print("[HabitsViewModel] apply now=\(nowItems.count) upcoming=\(upcomingItems.count) completed=\(completedItems.count) skipped=\(skippedItems.count)")
#endif
        isStale = false

        // Auto-start blocking for schedule habits that are in "now" (active window)
        autoStartBlockingForActiveSchedules(bundle.now)
        refreshMainRowSections(now: Date(), force: true)
    }

    /// Orders items using the saved habit order when available.
    /// If no saved order exists, preserves the current on-screen order to avoid jumps.
    private func orderedBySavedOrExisting(_ items: [HabitInstance], idKeyPath: KeyPath<HabitInstance, UUID> = \.id) -> [HabitInstance] {
        let saved = data.orderStore.savedOrder
        if !saved.isEmpty {
            return data.orderStore.sortedByOrder(items, idKeyPath: idKeyPath)
        }
        // Preserve existing on-screen order if we have one.
        guard !orderedListItems.isEmpty else { return items }
        let itemMap = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { current, _ in current })
        var seen = Set<UUID>()
        var ordered: [HabitInstance] = []
        for item in orderedListItems {
            if let resolved = itemMap[item.id], seen.insert(item.id).inserted {
                ordered.append(resolved)
            }
        }
        for item in items where seen.insert(item.id).inserted {
            ordered.append(item)
        }
        return ordered
    }
    
    // MARK: - Load Apply

    private func markSkipped(_ habit: HabitInstance) -> HabitInstance {
        // Used for both explicit skips and local disable windows in the list.
        var updated = habit
        updated.completed = false
        updated.skipped = true
        updated.hasBeenStarted = false
        return updated
    }

    private func mergeSkipped(existing: [HabitInstance], added: [HabitInstance]) -> [HabitInstance] {
        guard !added.isEmpty else { return existing }
        var seen = Set(existing.map(\.id))
        var merged = existing
        for item in added where !seen.contains(item.id) {
            merged.append(item)
            seen.insert(item.id)
        }
        return merged
    }
    
    // MARK: - Auto Blocking

    /// Auto-starts app blocking for schedule habits that are currently in their active window.
    private func autoStartBlockingForActiveSchedules(_ nowHabits: [HabitInstance]) {
        // Only process schedule habits that are not completed.
        // Note: Don't filter by visionGroupId here — the blocking service has fallback
        // logic to fetch visionGroupId from DB if it's nil in memory.
        let breakReader = HabitBreakStateReader(shieldRepository: systemServices.shieldRepository)
        let scheduleHabits = nowHabits.filter {
            $0.type == .schedule &&
            !$0.completed &&
            breakReader.breakStartTime(habitId: $0.id) == nil
        }
        guard !scheduleHabits.isEmpty else { return }
        
        #if DEBUG
        print("🔒 [HabitsViewModel] Auto-starting blocking for \(scheduleHabits.count) schedule habit(s)")
        for h in scheduleHabits {
            print("   → \(h.name) (visionGroupId: \(h.visionGroupId?.uuidString ?? "nil"))")
        }
        #endif
        
        Task {
            for habit in scheduleHabits {
                _ = await actions.blocking.startBlocking(instance: habit)
            }
        }

        if let candidate = scheduleHabits.max(by: { ($0.startAt ?? .distantPast) < ($1.startAt ?? .distantPast) }) {
            Task { await systemServices.liveActivityService.startOrUpdate(for: candidate) }
        }
    }

    // MARK: - Streaks

    /// Refreshes the user's day-streak value (consecutive days with at least
    /// one completed habit) as of the given date.
    func refreshDayStreak(asOf date: Date) async {
        let value = await queryService.dayStreak(asOf: date)
        dayStreak = value
    }

    /// Refreshes the login streak (consecutive days with activity).
    /// Shows cached value immediately, then recalculates in background.
    func refreshLoginStreak() async {
        // 1) Show cached value immediately for instant UI
        if let authStore = sessionProvider as? AuthStore,
           let cachedStreak = authStore.userProfile?.stats.loginStreak {
            loginStreak = cachedStreak
            #if DEBUG
            print("🔥 [HabitsVM] Login streak from cache: \(cachedStreak)")
            #endif
        }
        
        // 2) Recalculate in background (non-blocking)
        let currentStreak = loginStreak
        Task { @MainActor [weak self] in
            do {
                guard let self else { return }
                let correctedStreak = try await self.account.loginStreak.recalculateStreak()
                if currentStreak != correctedStreak {
                    self.loginStreak = correctedStreak
                    #if DEBUG
                    print("🔄 [HabitsVM] Login streak updated: \(correctedStreak)")
                    #endif
                }
            } catch {
                #if DEBUG
                print("⚠️ [HabitsVM] Background streak recalculation failed: \(error)")
                #endif
            }
        }
    }

}

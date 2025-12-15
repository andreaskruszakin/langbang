import Foundation
import SwiftUI

@MainActor
extension HabitsViewModel {
    /// Invalidate both memory and disk cache for the current day.
    func invalidateCacheForCurrentDay() {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        cacheService.invalidate(dayKey: dayKey)
    }

    /// Instantly toggle a habit between completed/non-completed in local state.
    /// This provides immediate visual feedback before the server sync completes.
    func applyOptimisticToggle(habitId: UUID) {
        // Find the habit in any list
        if let idx = completedItems.firstIndex(where: { $0.id == habitId }) {
            // Was completed → move to now (undo)
            var habit = completedItems.remove(at: idx)
            habit.completed = false
            nowItems.append(habit) // keep insertion order; no resort
            updateProgressStoreAfterOptimistic()
            return
        }
        if let idx = nowItems.firstIndex(where: { $0.id == habitId }) {
            // Was in now → move to completed (complete)
            var habit = nowItems.remove(at: idx)
            habit.completed = true
            completedItems.append(habit) // keep insertion order; no resort
            updateProgressStoreAfterOptimistic()
            return
        }
        if let idx = upcomingItems.firstIndex(where: { $0.id == habitId }) {
            // Upcoming started → move to now
            let habit = upcomingItems.remove(at: idx)
            nowItems.append(habit) // append to end to match "latest start at bottom"
            updateProgressStoreAfterOptimistic()
            return
        }
    }

    /// Optimistic update for starting a habit (play button).
    /// Moves from upcoming to the bottom of now list.
    func applyOptimisticStart(habitId: UUID) {
        guard let idx = upcomingItems.firstIndex(where: { $0.id == habitId }) else { return }
        let habit = upcomingItems.remove(at: idx)
        // Append to end - newest starts at bottom
        nowItems.append(habit)
        updateProgressStoreAfterOptimistic()
    }

    private func updateProgressStoreAfterOptimistic() {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        let total = nowItems.count + upcomingItems.count + completedItems.count + skippedItems.count
        if total > 0 {
            let override = DayProgress(dayKey: dayKey, total: total, completed: completedItems.count)
            progressStore.upsert(override)
        }
    }
    
    /// Optimistic update for skipping a habit.
    /// Moves from now/upcoming to skipped list.
    func applyOptimisticSkip(habitId: UUID) {
        if let idx = nowItems.firstIndex(where: { $0.id == habitId }) {
            var habit = nowItems.remove(at: idx)
            habit.skipped = true
            skippedItems.append(habit)
            updateProgressStoreAfterOptimistic()
            return
        }
        if let idx = upcomingItems.firstIndex(where: { $0.id == habitId }) {
            var habit = upcomingItems.remove(at: idx)
            habit.skipped = true
            skippedItems.append(habit)
            updateProgressStoreAfterOptimistic()
            return
        }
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

    // MARK: - Realtime
    func subscribeRealtime(for day: Date) {
        let dayKey = dayKeyProvider.dayKey(for: day, timeZone: nil)
        guard !dayKey.isEmpty else { return }
        guard hasAnyHabits else {
            Task { await realtimeService.stop(reason: "no-habits") }
            return
        }
        Task { [weak self] in
            guard let self else { return }
            await self.realtimeService.subscribe(to: dayKey) { [weak self] in
                self?.scheduleReload()
            }
        }
    }

    func scheduleReload() {
        reloadScheduler.scheduleRealtimeReload { [weak self] in
            guard let self else { return }
            await self.load(force: true)
        }
    }

    /// Coalesces mutation-triggered reloads to avoid rapid duplicate fetches.
    func enqueueMutationReload() {
        reloadScheduler.enqueueMutationReload { [weak self] in
            guard let self else { return }
            await self.load(force: true)
        }
    }

    func apply(bundle: HabitDayBundle, dayProgress: [DayProgress]) {
        let previousHasHabits = hasAnyHabits
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            nowItems = bundle.now
            upcomingItems = bundle.upcoming
            completedItems = bundle.completed
            skippedItems = bundle.skipped
            progressStore.update(progresses: dayProgress)
            // Ensure the selected day's progress matches the on-screen bundle counts
            let totalForSelected = bundle.now.count + bundle.upcoming.count + bundle.completed.count + bundle.skipped.count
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
        progressStore.logDebugSnapshot(prefix: "apply")
        print("[HabitsViewModel] apply now=\(nowItems.count) upcoming=\(upcomingItems.count) completed=\(completedItems.count) skipped=\(skippedItems.count)")
#endif
        visionInsights = visionInsightsService.insights(from: bundle)
        hasAnyHabits = !(nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty && skippedItems.isEmpty)

        if hasAnyHabits {
            if !previousHasHabits {
                subscribeRealtime(for: selectedDate)
            }
        } else {
            Task { await realtimeService.stop(reason: "no-habits") }
        }
        
        // Auto-start blocking for schedule habits that are in "now" (active window)
        autoStartBlockingForActiveSchedules(bundle.now)
    }
    
    /// Auto-starts app blocking for schedule habits that are currently in their active window.
    private func autoStartBlockingForActiveSchedules(_ nowHabits: [HabitInstance]) {
        // Only process schedule habits that are not completed.
        // Note: Don't filter by visionGroupId here — the blocking service has fallback
        // logic to fetch visionGroupId from DB if it's nil in memory.
        let scheduleHabits = nowHabits.filter { $0.type == .schedule && !$0.completed }
        guard !scheduleHabits.isEmpty else { return }
        
        #if DEBUG
        print("🔒 [HabitsViewModel] Auto-starting blocking for \(scheduleHabits.count) schedule habit(s)")
        for h in scheduleHabits {
            print("   → \(h.name) (visionGroupId: \(h.visionGroupId?.uuidString ?? "nil"))")
        }
        #endif
        
        Task {
            for habit in scheduleHabits {
                await HabitBlockingService.shared.autoStartBlockingForSchedule(habit)
            }
        }
    }

    // MARK: - Streaks

    /// Refreshes the user's day-streak value (consecutive days with at least
    /// one completed habit) as of the given date.
    func refreshDayStreak(asOf date: Date) async {
        let value = await statsService.refreshDayStreak(asOf: date)
        dayStreak = value
    }

    /// Refreshes the login streak (consecutive days app was opened).
    /// This matches the streak shown in ProfileView and LeaderboardView.
    func refreshLoginStreak() async {
        // First try from cached user profile
        if let streak = SupabaseManager.shared.userProfile?.stats.loginStreak {
            loginStreak = streak
        } else {
            // Fallback: fetch from service
            do {
                loginStreak = try await LoginStreakService.shared.fetchCurrentStreak()
            } catch {
                #if DEBUG
                print("⚠️ [HabitsVM] Failed to fetch login streak: \(error)")
                #endif
            }
        }
    }

}

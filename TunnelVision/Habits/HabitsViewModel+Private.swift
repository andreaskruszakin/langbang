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
        let total = nowItems.count + upcomingItems.count + completedItems.count
        if total > 0 {
            let override = DayProgress(dayKey: dayKey, total: total, completed: completedItems.count)
            progressStore.upsert(override)
        }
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
            progressStore.update(progresses: dayProgress)
            // Ensure the selected day's progress matches the on-screen bundle counts
            let totalForSelected = bundle.now.count + bundle.upcoming.count + bundle.completed.count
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
        print("[HabitsViewModel] apply now=\(nowItems.count) upcoming=\(upcomingItems.count) completed=\(completedItems.count)")
#endif
        visionInsights = visionInsightsService.insights(from: bundle)
        hasAnyHabits = !(nowItems.isEmpty && upcomingItems.isEmpty && completedItems.isEmpty)

        if hasAnyHabits {
            if !previousHasHabits {
                subscribeRealtime(for: selectedDate)
            }
        } else {
            Task { await realtimeService.stop(reason: "no-habits") }
        }
    }

    // MARK: - Streaks

    /// Refreshes the user's day-streak value (consecutive days with at least
    /// one completed habit) as of the given date.
    func refreshDayStreak(asOf date: Date) async {
        let value = await statsService.refreshDayStreak(asOf: date)
        dayStreak = value
    }

    /// Refreshes the total number of unique days where at least one habit was completed.
    /// This value never resets (unlike consecutive streak) and matches ProfileView logic.
    func refreshTotalCompletedDays() async {
        totalCompletedDays = await statsService.refreshTotalCompletedDays()
    }

}

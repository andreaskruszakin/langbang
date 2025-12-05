import Foundation
import SwiftUI

@MainActor
extension HabitsViewModel {
    /// Invalidate both memory and disk cache for the current day.
    func invalidateCacheForCurrentDay() {
        let dayKey = dayKeyProvider.dayKey(for: selectedDate, timeZone: nil)
        cacheService.invalidate(dayKey: dayKey)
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

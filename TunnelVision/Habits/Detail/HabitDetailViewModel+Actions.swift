import Foundation

@MainActor
extension HabitDetailViewModel {
    // MARK: - Actions

    func start() {
        #if DEBUG
        print("🚀 [HabitDetailVM] start() called for habit \(habitId)")
        #endif
        Task {
            do {
                try await feedService.start(habitId: habitId, date: date)
                // Notify list to refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
                await loadProgressSnapshot()
                await refreshStreakCount()
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] start() failed: \(error.localizedDescription)")
                #endif
                errorMessage = error.localizedDescription
            }
        }
    }

    func complete() {
        Task {
            do {
                _ = try await feedService.complete(habitId: habitId, date: date)
                // After complete, refresh progress and streak
                await loadProgressSnapshot()
                await refreshStreakCount()
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] complete() failed: \(error.localizedDescription)")
                #endif
                errorMessage = error.localizedDescription
            }
        }
    }

    func undo() {
        Task {
            do {
                try await feedService.uncomplete(habitId: habitId, date: date)
                await loadProgressSnapshot()
                await refreshStreakCount()
                // Notify HabitsViewModel to refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] Undo failed: \(error.localizedDescription)")
                #endif
                errorMessage = error.localizedDescription
            }
        }
    }

    func secondaryAction() { /* pause/break/add-progress */ }

    func refreshStreakCount() async {
        streakCount = await statsService.refreshDayStreak(asOf: date)
    }
}

import Foundation

@MainActor
extension HabitDetailViewModel {
    // MARK: - Actions
    
    private struct UIStateSnapshot {
        let isCompleted: Bool
        let isActive: Bool
        let progressFraction: Double
        let countdownText: String
        let windowStart: String
        let windowEnd: String
        let currentInstance: HabitInstance?
    }
    
    private func snapshotState() -> UIStateSnapshot {
        UIStateSnapshot(
            isCompleted: isCompleted,
            isActive: isActive,
            progressFraction: progressFraction,
            countdownText: countdownText,
            windowStart: windowStart,
            windowEnd: windowEnd,
            currentInstance: currentInstance
        )
    }
    
    private func restore(_ snapshot: UIStateSnapshot) {
        isCompleted = snapshot.isCompleted
        isActive = snapshot.isActive
        progressFraction = snapshot.progressFraction
        countdownText = snapshot.countdownText
        windowStart = snapshot.windowStart
        windowEnd = snapshot.windowEnd
        currentInstance = snapshot.currentInstance
        updateSummaryText()
    }
    
    private func applyOptimisticStart() {
        isActive = true
        isCompleted = false
        countdownText = "Starting..."
        updateSummaryText()
    }
    
    private func applyOptimisticComplete() {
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
    
    private func applyOptimisticUndo() {
        isCompleted = false
        isActive = false
        if let instance = currentInstance {
            recalcProgress(from: instance)
        } else {
            progressFraction = 0
            countdownText = "Today"
        }
        updateSummaryText()
    }
    
    private func recalcProgress(from instance: HabitInstance) {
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

    func start() {
        guard !isMutating else { return }
        isMutating = true
        #if DEBUG
        print("🚀 [HabitDetailVM] start() called for habit \(habitId)")
        #endif
        let snapshot = snapshotState()
        applyOptimisticStart()
        Task {
            do {
                // CAS disabled for now due to timestamp precision issues
                try await feedService.start(habitId: habitId, date: date, ifUnchangedSince: nil)
                // Notify list to refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
                await loadProgressSnapshot()
                await refreshStreakCount()
            } catch ServiceError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] start() failed: \(error.localizedDescription)")
                #endif
                restore(snapshot)
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }

    func complete() {
        guard !isMutating else { return }
        isMutating = true
        let snapshot = snapshotState()
        applyOptimisticComplete()
        Task {
            do {
                // CAS disabled for now due to timestamp precision issues
                _ = try await feedService.complete(habitId: habitId, date: date, ifUnchangedSince: nil)
                // After complete, refresh progress and streak
                await loadProgressSnapshot()
                await refreshStreakCount()
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } catch ServiceError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] complete() failed: \(error.localizedDescription)")
                #endif
                restore(snapshot)
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }

    func undo() {
        guard !isMutating else { return }
        isMutating = true
        let snapshot = snapshotState()
        applyOptimisticUndo()
        Task {
            do {
                // CAS disabled for now due to timestamp precision issues
                try await feedService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
                await loadProgressSnapshot()
                await refreshStreakCount()
                // Notify HabitsViewModel to refresh
                NotificationCenter.default.post(name: .habitUpdated, object: habitId)
            } catch ServiceError.conflict {
                conflictBanner = "Updated elsewhere. Showing latest."
                await loadProgressSnapshot()
                restore(snapshot)
            } catch {
                #if DEBUG
                print("❌ [HabitDetailVM] Undo failed: \(error.localizedDescription)")
                #endif
                restore(snapshot)
                errorMessage = error.localizedDescription
            }
            isMutating = false
        }
    }

    func secondaryAction() { /* pause/break/add-progress */ }

    func refreshStreakCount() async {
        streakCount = await statsService.refreshDayStreak(asOf: date)
    }
}

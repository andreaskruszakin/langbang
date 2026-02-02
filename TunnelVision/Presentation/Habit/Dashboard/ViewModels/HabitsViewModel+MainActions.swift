import Foundation

@MainActor
extension HabitsViewModel {
    func handleMainAction(for item: HabitInstance) {
        guard !item.completed, !item.skipped else { return }
        switch item.type {
        case .track:
            handleTrackMainAction(item)
        case .timer, .schedule:
            if item.hasBeenStarted {
                complete(habitId: item.id)
            } else {
                start(habitId: item.id)
            }
        }
    }

    private func handleTrackMainAction(_ item: HabitInstance) {
        guard case .reps(let done, let total) = item.progress else { return }
        let normalizedTotal = max(total, 1)
        let next = min(normalizedTotal, done + 1)
        let ratio = Double(next) / Double(normalizedTotal)
        let progress = HabitProgress.reps(done: next, total: normalizedTotal)
        applyOptimisticProgressUpdate(habitId: item.id, progress: progress, completed: next >= normalizedTotal)
        updateTrackProgress(habitId: item.id, ratio: ratio)
    }
}

import Foundation

@MainActor
extension HabitsViewModel {
    func handleMainAction(for item: HabitInstance) {
        guard !item.completed, !item.skipped else { return }
        let actionDate = occurrenceDate(for: item)
        switch item.type {
        case .track:
            handleTrackMainAction(item, actionDate: actionDate)
        case .timer, .schedule:
            if item.hasBeenStarted {
                complete(habitId: item.id, date: actionDate)
            } else {
                start(habitId: item.id, date: actionDate)
            }
        }
    }

    private func handleTrackMainAction(_ item: HabitInstance, actionDate: Date) {
        guard case .reps(let done, let total) = item.progress else { return }
        let normalizedTotal = max(total, 1)
        let next = min(normalizedTotal, done + 1)
        let ratio = Double(next) / Double(normalizedTotal)
        let progress = HabitProgress.reps(done: next, total: normalizedTotal)
        applyOptimisticProgressUpdate(habitId: item.id, progress: progress, completed: next >= normalizedTotal)
        updateTrackProgress(habitId: item.id, ratio: ratio, date: actionDate)
    }
}

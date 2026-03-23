import Foundation

@MainActor
extension HabitsViewModel {
    func playCheckmarkActionSoundIfNeeded(_ style: HabitRowActionStyle) {
        guard isCheckmarkAction(style) else { return }
        soundService.play(.habitCheckmarkTap)
    }

    func handleMainAction(for item: HabitInstance) {
        guard !item.completed, !item.skipped else { return }
        let actionDate = occurrenceDate(for: item)
        switch item.type {
        case .track:
            handleTrackMainAction(item, actionDate: actionDate)
        case .timer, .schedule:
            let actionDayKey = dayKeyProvider.dayKey(for: actionDate, timeZone: nil)
            let wasResetToday = systemServices.shieldRepository.wasResetToday(
                habitId: item.id,
                dayKey: actionDayKey
            )
            let resolver = TimerStateResolver(shieldRepository: systemServices.shieldRepository)
            let isActive = resolver.resolve(
                instance: item,
                dayKey: actionDayKey,
                wasResetToday: wasResetToday
            ).isActive

            if isActive {
                complete(habitId: item.id, date: actionDate, source: .mainQuickAction)
            } else {
                start(habitId: item.id, date: actionDate)
            }
        }
    }

    private func isCheckmarkAction(_ style: HabitRowActionStyle) -> Bool {
        switch style {
        case .complete, .progressComplete:
            return true
        case .add, .progressAdd, .start:
            return false
        }
    }

    private func handleTrackMainAction(_ item: HabitInstance, actionDate: Date) {
        guard !isHealthLinkedHabit(item.id) else { return }
        guard case .reps(let done, let total) = item.progress else { return }
        let actionDayKey = dayKeyProvider.dayKey(for: actionDate, timeZone: nil)
        let hadCompletedTodayBeforeAction = completedItems.contains { completedItem in
            completedItem.resolvedOccurrenceDayKey(fallbackDayKey: actionDayKey) == actionDayKey
        }
        let normalizedTotal = max(total, 1)
        let next = min(normalizedTotal, done + 1)
        let ratio = Double(next) / Double(normalizedTotal)
        let crossedToCompleted = done < normalizedTotal && next >= normalizedTotal
        let previousDayStreak = dayStreak
        let progress = HabitProgress.reps(done: next, total: normalizedTotal)
        applyOptimisticProgressUpdate(habitId: item.id, progress: progress, completed: next >= normalizedTotal)
        if crossedToCompleted {
            registerMainCardRewardCompletion(habitId: item.id, completionDate: actionDate)
            #if DEBUG
            print("✅ [ReviewPrompt] HabitsMain track crossed to complete. Calling giftCardManager.onHabitCompleted() habitId=\(item.id)")
            #endif
            giftCardManager.onHabitCompleted()
        }
        let completionContext = crossedToCompleted
            ? MainTrackCompletionContext(
                previousDayStreak: previousDayStreak,
                isFirstCompletionToday: !hadCompletedTodayBeforeAction
            )
            : nil
        updateTrackProgress(
            habitId: item.id,
            ratio: ratio,
            date: actionDate,
            trackCompletionContext: completionContext
        )
    }
}

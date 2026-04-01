import Foundation

public final class HabitSharedMomentumService: Sendable {
    private let habitRepository: HabitRepositoryProtocol

    public init(habitRepository: HabitRepositoryProtocol) {
        self.habitRepository = habitRepository
    }

    public func loadSnapshot(
        habitId: UUID,
        weekFromDayKey: String,
        weekToDayKey: String,
        today: Date = Date.now
    ) async throws -> HabitSharedMomentumSnapshot {
        let habit = try await habitRepository.fetchHabit(id: habitId)
        return try await loadSnapshot(
            habit: habit,
            weekFromDayKey: weekFromDayKey,
            weekToDayKey: weekToDayKey,
            today: today
        )
    }

    public func loadSnapshot(
        habit: Habit,
        weekFromDayKey: String,
        weekToDayKey: String,
        today: Date = Date.now
    ) async throws -> HabitSharedMomentumSnapshot {
        let scheduledDays = resolvedScheduledDays(for: habit)
        let historyFromDayKey = DomainDateUtils.dayKey(for: habit.createdAt)
        let historyToDayKey = DomainDateUtils.dayKey(for: today)

        let rows = try await habitRepository.fetchHabitBuddyDayProgress(
            habitId: habit.id,
            fromDayKey: historyFromDayKey,
            toDayKey: historyToDayKey
        )

        let baseSnapshot = HabitSharedMomentumCalculator.calculateMomentum(
            createdAt: habit.createdAt,
            scheduledDays: scheduledDays,
            dayProgress: rows,
            today: today
        )

        let weekRows = rows.filter { row in
            row.dayKey >= weekFromDayKey && row.dayKey <= weekToDayKey && row.completed
        }
        let participantWeekCompletedDayKeys = Dictionary(grouping: weekRows, by: \.userId)
            .mapValues { Set($0.map(\.dayKey)) }

        return HabitSharedMomentumSnapshot(
            momentum: baseSnapshot.momentum,
            sharedCompletedDayKeys: baseSnapshot.sharedCompletedDayKeys,
            sharedSkippedDayKeys: baseSnapshot.sharedSkippedDayKeys,
            participantWeekCompletedDayKeys: participantWeekCompletedDayKeys
        )
    }

    private func resolvedScheduledDays(for habit: Habit) -> Set<Int> {
        if habit.recurrence.frequency == .daily
            || habit.recurrence.days.isEmpty
            || isWeeklyTargetRecurrence(habit.recurrence) {
            return Set(1...7)
        }

        return habit.recurrence.days
    }

    private func isWeeklyTargetRecurrence(_ recurrence: Habit.RecurrenceData) -> Bool {
        if let target = recurrence.timesPerWeekTarget, target > 0 {
            return true
        }

        // Backward-compatible fallback for synthetic weekly-target encoding.
        guard recurrence.frequency == .weekly, recurrence.days.count > 1 else { return false }
        let clampedCount = min(6, recurrence.days.count)
        return recurrence.days == Set(1...clampedCount)
    }
}

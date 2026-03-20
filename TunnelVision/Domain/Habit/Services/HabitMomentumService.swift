import Foundation

/// Service for calculating habit momentum (consecutive day streak with penalties).
/// Coordinates between data access and the pure calculation logic.
public final class HabitMomentumService: Sendable {
    private let habitRepository: HabitRepositoryProtocol
    
    public init(habitRepository: HabitRepositoryProtocol) {
        self.habitRepository = habitRepository
    }
    
    /// Calculate momentum for a habit based on completion history.
    public func loadMomentum(habitId: UUID) async throws -> Int {
        // Fetch required data in parallel using repository
        async let habitTask = self.habitRepository.fetchHabit(id: habitId)
        async let completedTask = self.habitRepository.fetchHabitCompletions(habitId: habitId)
        async let skippedTask = self.habitRepository.fetchHabitSkips(habitId: habitId)
        
        let (habit, completions, skips) = try await (habitTask, completedTask, skippedTask)
        let completedDayKeys = Set(completions.map(\.dayKey))
        let skippedDayKeys = Set(skips.map(\.dayKey))
        
        // Get scheduled days from domain model
        let scheduledDays: Set<Int>
        if habit.recurrence.frequency == .daily
            || habit.recurrence.days.isEmpty
            || isWeeklyTargetRecurrence(habit.recurrence) {
            scheduledDays = Set(1...7)
        } else {
            scheduledDays = habit.recurrence.days
        }
        
        // Calculate momentum using pure logic
        return HabitMomentumCalculator.calculateMomentum(
            createdAt: habit.createdAt,
            scheduledDays: scheduledDays,
            completedDays: completedDayKeys,
            skippedDays: skippedDayKeys
        )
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

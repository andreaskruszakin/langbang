import Foundation
import Supabase

// MARK: - HabitMomentumService

/// Service for calculating habit momentum (consecutive day streak with penalties)
final class HabitMomentumService {
    private let habitRepository: HabitRepositoryProtocol
    
    init(habitRepository: HabitRepositoryProtocol) {
        self.habitRepository = habitRepository
    }
    
    // MARK: - Load Momentum
    
    /// Calculate momentum for a habit based on completion history
    /// - Completed days: +1
    /// - Skipped days: 0 (neutral - acknowledged skip, no penalty)
    /// - Missed days (not completed, not skipped): -1
    func loadMomentum(habitId: UUID) async throws -> Int {
        // Fetch required data in parallel using repository
        async let habitTask = self.habitRepository.fetchHabit(id: habitId)
        async let completedTask = self.habitRepository.fetchHabitCompletions(habitId: habitId)
        async let skippedTask = self.habitRepository.fetchHabitSkips(habitId: habitId)
        
        let (habit, completions, skips) = try await (habitTask, completedTask, skippedTask)
        let completedDayKeys = completions.map(\.dayKey)
        let skippedDayKeys = skips.map(\.dayKey)
        
        // Get scheduled days from domain model
        let scheduledDays: Set<Int>
        if habit.recurrence.frequency == .daily || habit.recurrence.days.isEmpty {
            scheduledDays = Set(1...7)
        } else {
            scheduledDays = habit.recurrence.days
        }
        
        #if DEBUG
        print("🔍 [Momentum] frequency_type: \(habit.recurrence.frequency.rawValue)")
        print("🔍 [Momentum] scheduledDays: \(scheduledDays)")
        #endif
        
        // Get completed and skipped day keys
        let completedDays = Set(completedDayKeys)
        let skippedDays = Set(skippedDayKeys)
        
        // Calculate momentum
        return calculateMomentum(
            createdAt: habit.createdAt,
            scheduledDays: scheduledDays,
            completedDays: completedDays,
            skippedDays: skippedDays
        )
    }
    
    // MARK: - Scheduled Days
    
    // Removed getScheduledDays as it's now handled inline using domain model
    
    // MARK: - Momentum Calculation
    
    /// Calculate momentum with the following rules:
    /// - Completed day: +1
    /// - Skipped day: 0 (neutral - acknowledged skip)
    /// - Missed day (not completed, not skipped): -1
    private func calculateMomentum(
        createdAt: Date,
        scheduledDays: Set<Int>,
        completedDays: Set<String>,
        skippedDays: Set<String>
    ) -> Int {
        // Use centralized dayKey formatter
        let dayFormatter = AppDateFormatters.dayKey
        
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = .current
        
        let startOfCreatedAt = calendar.startOfDay(for: createdAt)
        var cursor = startOfCreatedAt
        let todayStart = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? Date()
        
        var momentum = 0
        
        // Walk from creation date to yesterday
        while cursor <= yesterday {
            let swiftWeekday = calendar.component(.weekday, from: cursor)
            let isoDow = swiftWeekdayToISO(swiftWeekday)
            
            if scheduledDays.contains(isoDow) {
                let dayKey = dayFormatter.string(from: cursor)
                if completedDays.contains(dayKey) {
                    // Completed: +1
                    momentum += 1
                } else if skippedDays.contains(dayKey) {
                    // Skipped: neutral (no change) - user acknowledged they didn't do it
                    // Do nothing
                } else {
                    // Missed: -1
                    momentum = max(0, momentum - 1)
                }
            }
            
            cursor = calendar.date(byAdding: .day, value: 1, to: cursor) ?? cursor
        }
        
        // Check today
        let todaySwiftWeekday = calendar.component(.weekday, from: todayStart)
        let todayIsoDow = swiftWeekdayToISO(todaySwiftWeekday)
        if scheduledDays.contains(todayIsoDow) {
            let todayKey = dayFormatter.string(from: todayStart)
            if completedDays.contains(todayKey) {
                momentum += 1
            }
            // Skipped today = neutral (no bonus, no penalty)
            // Missed today = not penalized yet (day not over)
        }
        
        return momentum
    }
    
    /// Convert Swift weekday (1=Sun...7=Sat) to ISO (1=Mon...7=Sun)
    private func swiftWeekdayToISO(_ swiftWeekday: Int) -> Int {
        swiftWeekday == 1 ? 7 : swiftWeekday - 1
    }
}

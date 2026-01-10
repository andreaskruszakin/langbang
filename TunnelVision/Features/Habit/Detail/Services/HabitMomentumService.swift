import Foundation
import Supabase

// MARK: - HabitMomentumService

/// Service for calculating habit momentum (consecutive day streak with penalties)
final class HabitMomentumService {
    private let client: SupabaseClient
    private let repository: RepositoryProtocol
    
    init(
        client: SupabaseClient = SupabaseManager.shared.client,
        repository: RepositoryProtocol = SupabaseManager.shared.repository
    ) {
        self.client = client
        self.repository = repository
    }
    
    // MARK: - Load Momentum
    
    /// Calculate momentum for a habit based on completion history
    /// - Completed days: +1
    /// - Skipped days: 0 (neutral - acknowledged skip, no penalty)
    /// - Missed days (not completed, not skipped): -1
    func loadMomentum(habitId: UUID) async throws -> Int {
        let habitIdStr = habitId.uuidString.lowercased()
        
        // Fetch required data in parallel using repository
        async let habitTask = repository.fetchHabitForMomentum(id: habitId)
        async let recurrenceTask = repository.fetchHabitRecurrenceDays(habitIds: [habitIdStr])
        async let completedTask = repository.fetchCompletedDayKeysByHabit(habitId: habitId)
        async let skippedTask = repository.fetchSkippedDayKeys(habitId: habitId)
        
        let (habit, recurrenceRows, completedDayKeys, skippedDayKeys) = try await (habitTask, recurrenceTask, completedTask, skippedTask)
        
        guard let habit = habit else {
            return 0
        }
        
        // Get scheduled days
        let scheduledDays = getScheduledDays(frequencyType: habit.frequency_type.rawValue, recurrenceRows: recurrenceRows)
        
        #if DEBUG
        print("🔍 [Momentum] frequency_type: \(habit.frequency_type.rawValue)")
        print("🔍 [Momentum] scheduledDays: \(scheduledDays)")
        #endif
        
        // Get completed and skipped day keys
        let completedDays = Set(completedDayKeys)
        let skippedDays = Set(skippedDayKeys)
        
        // Calculate momentum
        return calculateMomentum(
            createdAt: habit.created_at,
            scheduledDays: scheduledDays,
            completedDays: completedDays,
            skippedDays: skippedDays
        )
    }
    
    // MARK: - Scheduled Days
    
    private func getScheduledDays(frequencyType: String?, recurrenceRows: [DBHabitRecurrenceDay]) -> Set<Int> {
        if frequencyType == "daily" || recurrenceRows.isEmpty {
            return Set(1...7)
        }
        return Set(recurrenceRows.map { Int($0.dow) })
    }
    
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
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "yyyy-MM-dd"
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.timeZone = .current
        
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
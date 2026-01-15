import Foundation

/// Timer habit handling for RetroactiveCompletionService.
extension RetroactiveCompletionService {
    
    // MARK: - Timer Habit Completion
    
    /// Find and complete timer habits that were started and their duration has elapsed.
    /// TODO: Reimplement using new domain model queries
    func findAndCompleteExpiredTimerHabits(userId: UUID) async throws -> CompletionResults {
        // Temporarily disabled during architecture migration
        // The old fetchActiveTimerOccurrences needs to be reimplemented with new domain queries
        #if DEBUG
        print("⏰ [RetroComplete] Timer retroactive completion temporarily disabled during migration")
        #endif
        return CompletionResults()
    }
    
    /// Legacy implementation - kept for reference
    func _findAndCompleteExpiredTimerHabits_legacy(userId: UUID) async throws -> CompletionResults {
        let results = CompletionResults()
        // TODO: Reimplement with new repository interface
        return results
    }
    
    // MARK: - Process Single Occurrence
    
    private func processTimerOccurrence(_ row: TimerOccurrenceRow) async throws -> (String, String)? {
        // Skip if already completed or skipped
        if let progress = row.habit_progress?.first,
           (progress.completed == true || progress.is_skipped == true) {
            return nil
        }
        
        // Check if timer duration has elapsed
        guard let startAt = row.start_at,
              let durationSeconds = row.habits.habit_timer?.duration_seconds else {
            return nil
        }
        
        let endTime = startAt.addingTimeInterval(TimeInterval(durationSeconds))
        guard endTime < Date() else { return nil }
        
        // Timer has expired - auto complete
        let habitName = row.habits.title ?? "Timer habit"
        #if DEBUG
        print("⏰ [RetroComplete] Completing timer \(habitName) for \(row.day_key)")
        #endif
        
        try await completeHabitForDay(habitId: row.habit_id, dayKey: row.day_key)
        return (habitName, row.day_key)
    }
}

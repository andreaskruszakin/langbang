import Foundation

/// Timer habit handling for RetroactiveCompletionService.
extension RetroactiveCompletionService {
    
    // MARK: - Timer Habit Completion
    
    /// Find and complete timer habits that were started and their duration has elapsed.
    func findAndCompleteExpiredTimerHabits(userId: UUID) async throws -> CompletionResults {
        var results = CompletionResults()
        
        let rows = try await fetchActiveTimerOccurrences(userId: userId)
        
        #if DEBUG
        print("⏰ [RetroComplete] Found \(rows.count) timer occurrence(s) to check")
        #endif
        
        for row in rows {
            if let completed = try await processTimerOccurrence(row) {
                results.add(habitName: completed.0, dayKey: completed.1)
            }
        }
        
        return results
    }
    
    // MARK: - Fetch Timer Occurrences
    
    private func fetchActiveTimerOccurrences(userId: UUID) async throws -> [TimerOccurrenceRow] {
        let res = try await client
            .from("habit_occurrences")
            .select("""
                id,
                habit_id,
                day_key,
                start_at,
                habits!inner(title,habit_type,habit_timer(duration_seconds)),
                habit_progress(completed,is_skipped)
            """)
            .eq("habits.user_id", value: userId.uuidString.lowercased())
            .eq("habits.habit_type", value: "timer")
            .not("start_at", operator: .is, value: "null")
            .execute()
        
        return try JSONDecoder.tv().decode([TimerOccurrenceRow].self, from: res.data)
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

// MARK: - Timer Models

extension RetroactiveCompletionService {
    /// Model for timer occurrence data from Supabase.
    struct TimerOccurrenceRow: Decodable {
        let id: UUID
        let habit_id: UUID
        let day_key: String
        let start_at: Date?
        let habits: HabitInfo
        let habit_progress: [ProgressInfo]?
        
        struct HabitInfo: Decodable {
            let title: String?
            let habit_type: String
            let habit_timer: HabitTimerInfo?
        }
        
        struct HabitTimerInfo: Decodable {
            let duration_seconds: Int
        }
        
        struct ProgressInfo: Decodable {
            let completed: Bool?
            let is_skipped: Bool?
        }
    }
}

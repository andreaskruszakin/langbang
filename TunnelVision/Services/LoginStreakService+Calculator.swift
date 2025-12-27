import Foundation

// MARK: - Streak Calculation Logic

extension LoginStreakService {
    
    /// Calculates streak considering habit completions on "missed" app-open days.
    /// If user didn't open the app but completed a habit, the streak continues.
    func calculateStreakWithHabitActivity(
        userId: UUID,
        today: String,
        lastActivityDate: String?,
        currentStreak: Int
    ) async -> Int {
        // If last activity was yesterday, simple increment
        if let lastDate = lastActivityDate, isYesterday(lastDate, relativeTo: today) {
            return currentStreak + 1
        }
        
        // If no last activity date, or it's today (handled above), start at 1
        guard let lastDate = lastActivityDate else {
            return 1
        }
        
        // Last activity was more than 1 day ago - check for habit completions in between
        let daysBetween = daysBetweenDates(from: lastDate, to: today)
        
        // If more than 30 days gap, don't check all - just start fresh
        if daysBetween > 30 {
            return 1
        }
        
        // Fetch all completed habit dates in the gap period
        let completedDates = await fetchCompletedHabitDates(
            userId: userId,
            fromDate: lastDate,
            toDate: today
        )
        
        #if DEBUG
        print("🔍 [LoginStreakService] Checking gap: \(lastDate) → \(today) (\(daysBetween) days)")
        print("📋 [LoginStreakService] Completed habit dates in gap: \(completedDates)")
        #endif
        
        // Check if there's continuous activity from lastActivityDate to today
        // We need habit completions for all days between lastActivityDate+1 and yesterday
        var consecutiveDays = currentStreak
        var checkDate = lastDate
        
        while true {
            guard let nextDate = nextDateKey(after: checkDate) else { break }
            
            if nextDate == today {
                // We've reached today - add 1 for today's activity (app open)
                consecutiveDays += 1
                break
            }
            
            // Check if there was a habit completion on this day
            if completedDates.contains(nextDate) {
                consecutiveDays += 1
                checkDate = nextDate
            } else {
                // Gap found - streak broken, count from first activity after gap
                #if DEBUG
                print("⚠️ [LoginStreakService] Gap found on \(nextDate) - recalculating streak")
                #endif
                return calculateStreakFromCompletions(completedDates: completedDates, today: today)
            }
        }
        
        return consecutiveDays
    }
    
    /// Calculates streak backwards from today based on completed habit dates.
    func calculateStreakFromCompletions(completedDates: Set<String>, today: String) -> Int {
        var streak = 1 // Today counts (app open)
        var checkDate = today
        
        while let previousDate = previousDateKey(before: checkDate) {
            if completedDates.contains(previousDate) {
                streak += 1
                checkDate = previousDate
            } else {
                break
            }
        }
        
        return streak
    }
    
    /// Fetches dates where user completed at least one habit.
    func fetchCompletedHabitDates(userId: UUID, fromDate: String, toDate: String) async -> Set<String> {
        do {
            let response = try await client
                .from("v_habits_in_progress")
                .select("day_key")
                .eq("user_id", value: userId.uuidString.lowercased())
                .eq("completed", value: true)
                .gte("day_key", value: fromDate)
                .lte("day_key", value: toDate)
                .execute()
            
            struct CompletionRow: Decodable {
                let day_key: String
            }
            
            let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: response.data)
            return Set(rows.map { $0.day_key })
        } catch {
            #if DEBUG
            print("⚠️ [LoginStreakService] Failed to fetch completed habit dates: \(error)")
            #endif
            return []
        }
    }
}


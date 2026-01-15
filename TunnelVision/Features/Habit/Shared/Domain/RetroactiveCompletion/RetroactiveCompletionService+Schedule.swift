import Foundation

/// Schedule habit handling for RetroactiveCompletionService.
extension RetroactiveCompletionService {
    
    // MARK: - Schedule Habit Completion
    
    /// Find and complete schedule habits that ended while app was closed.
    func findAndCompleteMissedScheduleHabits(userId: UUID) async throws -> CompletionResults {
        var results = CompletionResults()
        let habitRepository = await MainActor.run { SupabaseManager.shared.repositoryRegistry.habitRepository }
        let scheduleHabits = try await habitRepository.fetchScheduleHabits(userId: userId)
        guard !scheduleHabits.isEmpty else { return results }
        
        #if DEBUG
        print("⏰ [RetroComplete] Found \(scheduleHabits.count) schedule habit(s) to check")
        #endif
        
        // Check today and last 7 days for missed completions (per-habit timezone).
        for habit in scheduleHabits {
            let timezone = TimeZone(identifier: habit.timezone ?? "") ?? .current
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timezone
            let today = calendar.startOfDay(for: Date())
            
            for daysAgo in 0...7 {
                guard let targetDate = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
                let dayKey = DayKeyUtils.dayKey(targetDate, timeZone: timezone)
                
                guard isHabitScheduledFor(habit: habit, date: targetDate, timeZone: timezone) else { continue }
                
                if let completedHabit = try await processScheduleHabit(
                    habit,
                    dayKey: dayKey,
                    date: targetDate,
                    timeZone: timezone
                ) {
                    results.add(habitName: completedHabit.0, dayKey: completedHabit.1)
                }
            }
        }
        
        return results
    }
    
    // MARK: - Process Single Habit
    
    private func processScheduleHabit(
        _ habit: ScheduleHabitRow,
        dayKey: String,
        date: Date,
        timeZone: TimeZone
    ) async throws -> (String, String)? {
        let wasReset = HabitResetStateTracker.wasResetToday(habitId: habit.id, dayKey: dayKey)
        
        // If reset, only complete if it was actively started
        if wasReset {
            let isActive = try await checkIfHabitWasStarted(habitId: habit.id, dayKey: dayKey)
            guard isActive else { return nil }
        }
        
        let shouldComplete = try await shouldAutoComplete(
            habitId: habit.id,
            dayKey: dayKey,
            fromTime: habit.fromTime,
            toTime: habit.toTime,
            pastDate: date,
            wasReset: wasReset,
            timeZone: timeZone
        )
        
        guard shouldComplete else { return nil }
        
        let habitName = habit.title ?? "Schedule habit"
        #if DEBUG
        print("⏰ [RetroComplete] Completing \(habitName) for \(dayKey)")
        #endif
        
        try await completeHabitForDay(habitId: habit.id, dayKey: dayKey)
        
        if wasReset {
            HabitResetStateTracker.clearReset(habitId: habit.id, dayKey: dayKey)
        }
        
        return (habitName, dayKey)
    }
    
    // MARK: - Fetch & Check
    
    private func isHabitScheduledFor(habit: ScheduleHabitRow, date: Date, timeZone: TimeZone) -> Bool {
        if habit.frequency_type == "daily" { return true }
        
        if habit.frequency_type == "custom" && !habit.recurrenceDays.isEmpty {
            var calendar = Calendar(identifier: .iso8601)
            calendar.firstWeekday = 2
            calendar.timeZone = timeZone
            let weekday = calendar.component(.weekday, from: date)
            let isoWeekday = weekday == 1 ? 7 : weekday - 1
            return habit.recurrenceDays.contains(isoWeekday)
        }
        
        return true
    }
    
    func checkIfHabitWasStarted(habitId: UUID, dayKey: String) async throws -> Bool {
        let habitRepository = await MainActor.run { SupabaseManager.shared.repositoryRegistry.habitRepository }
        let rows = try await habitRepository.fetchHabitOccurrences(habitId: habitId, fromDayKey: dayKey, toDayKey: dayKey)
        return rows.first?.start_at != nil
    }
    
    // MARK: - Should Auto-Complete
    
    private func shouldAutoComplete(
        habitId: UUID,
        dayKey: String,
        fromTime: String?,
        toTime: String?,
        pastDate: Date,
        wasReset: Bool,
        timeZone: TimeZone
    ) async throws -> Bool {
        guard let fromTime, let toTime else {
            #if DEBUG
            print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): No from/to time")
            #endif
            return false
        }
        
        guard let endDate = scheduleEndDate(
            fromTime: fromTime,
            toTime: toTime,
            on: pastDate,
            timeZone: timeZone
        ) else {
            #if DEBUG
            print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): Could not compute end date")
            #endif
            return false
        }
        
        #if DEBUG
        print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): from=\(fromTime) to=\(toTime) endDate=\(endDate) now=\(Date()) passed=\(endDate <= Date())")
        #endif
        
        guard endDate <= Date() else { return false }
        
        let habitRepository = await MainActor.run { SupabaseManager.shared.repositoryRegistry.habitRepository }
        
        // Check existing occurrence
        let occurrences = try await habitRepository.fetchHabitOccurrences(habitId: habitId, fromDayKey: dayKey, toDayKey: dayKey)
        
        guard let occ = occurrences.first else {
            #if DEBUG
            print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): No occurrence, will create and complete")
            #endif
            return true // No occurrence = should create and complete
        }
        
        // Check if already completed/skipped
        let progress = try await SupabaseManager.shared.repositoryRegistry.habitRepository.fetchHabitProgressList(occurrenceId: occ.id)
        if let firstProg = progress.first, (firstProg.completed == true) { // TODO: Verify and add back if false || firstProg.is_skipped == true
            #if DEBUG
            print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): Already completed=\(firstProg.completed)") //skipped=\(firstProg.is_skipped)")
            #endif
            return false
        }
        
        // Check reset/make-up session
        if wasReset, let occEndAt = occ.end_at, occEndAt > Date() {
            #if DEBUG
            print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): Make-up session in progress until \(occEndAt)")
            #endif
            return false // Make-up still in progress
        }
        
        // Check late session
        if let startAt = occ.start_at, startAt > endDate {
            #if DEBUG
            print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): Late session in progress (started \(startAt))")
            #endif
            return false // Late session in progress
        }
        
        #if DEBUG
        print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): Should auto-complete!")
        #endif
        return true
    }
    
    // MARK: - Complete Habit
    
    func completeHabitForDay(habitId: UUID, dayKey: String) async throws {
        let habitRepository = await MainActor.run { SupabaseManager.shared.repositoryRegistry.habitRepository }
        try await habitRepository.upsertHabitProgress(
            habitId: habitId,
            dayKey: dayKey,
            value: 100,
            unit: "percent",
            completed: true
        )
    }
    
    // MARK: - Date Helpers
    
    private func scheduleEndDate(
        fromTime: String,
        toTime: String,
        on date: Date,
        timeZone: TimeZone
    ) -> Date? {
        guard let fromSeconds = HabitDateFormatter.secondsSinceMidnight(fromTime),
              let toSeconds = HabitDateFormatter.secondsSinceMidnight(toTime) else {
            return nil
        }
        
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let dayStart = calendar.startOfDay(for: date)
        let scheduledStart = dayStart.addingTimeInterval(TimeInterval(fromSeconds))
        var scheduledEnd = dayStart.addingTimeInterval(TimeInterval(toSeconds))
        
        if scheduledEnd <= scheduledStart {
            scheduledEnd = scheduledEnd.addingTimeInterval(86400)
        }
        
        return scheduledEnd
    }
}

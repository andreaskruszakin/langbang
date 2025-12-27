import Foundation

/// Schedule habit handling for RetroactiveCompletionService.
extension RetroactiveCompletionService {
    
    // MARK: - Schedule Habit Completion
    
    /// Find and complete schedule habits that ended while app was closed.
    func findAndCompleteMissedScheduleHabits(userId: UUID) async throws -> CompletionResults {
        var results = CompletionResults()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        let scheduleHabits = try await fetchScheduleHabits(userId: userId)
        guard !scheduleHabits.isEmpty else { return results }
        
        #if DEBUG
        print("⏰ [RetroComplete] Found \(scheduleHabits.count) schedule habit(s) to check")
        #endif
        
        // Check today and last 7 days for missed completions
        for daysAgo in 0...7 {
            guard let targetDate = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            let dayKey = targetDate.tv_dayKey()
            
            for habit in scheduleHabits {
                guard isHabitScheduledFor(habit: habit, date: targetDate) else { continue }
                
                if let completedHabit = try await processScheduleHabit(habit, dayKey: dayKey, date: targetDate) {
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
        date: Date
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
            wasReset: wasReset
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
    
    private func fetchScheduleHabits(userId: UUID) async throws -> [ScheduleHabitRow] {
        let res = try await client
            .from("habits")
            .select("id,title,frequency_type,habit_schedule(from_time,to_time),habit_recurrence_days(dow)")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("habit_type", value: "schedule")
            .eq("is_archived", value: false)
            .execute()
        
        return try JSONDecoder.tv().decode([ScheduleHabitRow].self, from: res.data)
    }
    
    private func isHabitScheduledFor(habit: ScheduleHabitRow, date: Date) -> Bool {
        if habit.frequency_type == "daily" { return true }
        
        if habit.frequency_type == "custom" && !habit.recurrenceDays.isEmpty {
            var calendar = Calendar(identifier: .iso8601)
            calendar.firstWeekday = 2
            let weekday = calendar.component(.weekday, from: date)
            let isoWeekday = weekday == 1 ? 7 : weekday - 1
            return habit.recurrenceDays.contains(isoWeekday)
        }
        
        return true
    }
    
    func checkIfHabitWasStarted(habitId: UUID, dayKey: String) async throws -> Bool {
        struct OccRow: Decodable { let start_at: Date? }
        
        let res = try await client
            .from("habit_occurrences")
            .select("start_at")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()
        
        let rows = try JSONDecoder.tv().decode([OccRow].self, from: res.data)
        return rows.first?.start_at != nil
    }
    
    // MARK: - Should Auto-Complete
    
    private func shouldAutoComplete(
        habitId: UUID,
        dayKey: String,
        fromTime: String?,
        toTime: String?,
        pastDate: Date,
        wasReset: Bool
    ) async throws -> Bool {
        guard let fromTime, let toTime else { return false }
        
        let endDate = dateFromTimeString(toTime, on: pastDate, fromTime: fromTime)
        guard let endDate, endDate < Date() else { return false }
        
        // Check existing occurrence
        struct OccRow: Decodable { let id: UUID; let start_at: Date?; let end_at: Date? }
        struct ProgRow: Decodable { let completed: Bool?; let is_skipped: Bool? }
        
        let occRes = try await client
            .from("habit_occurrences")
            .select("id,start_at,end_at")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()
        
        let occurrences = try JSONDecoder.tv().decode([OccRow].self, from: occRes.data)
        
        guard let occ = occurrences.first else {
            return true // No occurrence = should create and complete
        }
        
        // Check if already completed/skipped
        let progRes = try await client
            .from("habit_progress")
            .select("completed,is_skipped")
            .eq("occurrence_id", value: occ.id.uuidString.lowercased())
            .limit(1)
            .execute()
        
        let progRows = try JSONDecoder.tv().decode([ProgRow].self, from: progRes.data)
        if let prog = progRows.first, (prog.completed == true || prog.is_skipped == true) {
            return false
        }
        
        // Check reset/make-up session
        if wasReset, let occEndAt = occ.end_at, occEndAt > Date() {
            return false // Make-up still in progress
        }
        
        // Check late session
        if let startAt = occ.start_at, startAt > endDate {
            return false // Late session in progress
        }
        
        return true
    }
    
    // MARK: - Complete Habit
    
    func completeHabitForDay(habitId: UUID, dayKey: String) async throws {
        struct Params: Encodable {
            let habit_id: String
            let day_key: String
            let value: Double
            let unit: String
            let completed: Bool
        }
        
        let params = Params(
            habit_id: habitId.uuidString.lowercased(),
            day_key: dayKey,
            value: 100,
            unit: "percent",
            completed: true
        )
        
        _ = try await client.rpc("upsert_habit_progress", params: params).execute()
    }
    
    // MARK: - Date Helpers
    
    private func dateFromTimeString(_ timeStr: String, on date: Date, fromTime: String?) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        formatter.timeZone = .current
        
        guard let time = formatter.date(from: timeStr) else { return nil }
        
        let calendar = Calendar.current
        let timeComponents = calendar.dateComponents([.hour, .minute, .second], from: time)
        var dateComponents = calendar.dateComponents([.year, .month, .day], from: date)
        dateComponents.hour = timeComponents.hour
        dateComponents.minute = timeComponents.minute
        dateComponents.second = timeComponents.second
        
        guard var result = calendar.date(from: dateComponents) else { return nil }
        
        // Handle overnight schedules
        if let fromTimeStr = fromTime, let fromTimeDate = formatter.date(from: fromTimeStr) {
            let fromComponents = calendar.dateComponents([.hour, .minute], from: fromTimeDate)
            let toComponents = calendar.dateComponents([.hour, .minute], from: time)
            
            let fromMinutes = (fromComponents.hour ?? 0) * 60 + (fromComponents.minute ?? 0)
            let toMinutes = (toComponents.hour ?? 0) * 60 + (toComponents.minute ?? 0)
            
            if toMinutes < fromMinutes {
                result = calendar.date(byAdding: .day, value: 1, to: result) ?? result
            }
        }
        
        return result
    }
}

// MARK: - Schedule Habit Model

extension RetroactiveCompletionService {
    /// Model for schedule habit data from Supabase.
    struct ScheduleHabitRow: Decodable {
        let id: UUID
        let title: String?
        let frequency_type: String?
        let fromTime: String?
        let toTime: String?
        let recurrenceDays: [Int]
        
        enum CodingKeys: String, CodingKey {
            case id, title, frequency_type
            case schedule = "habit_schedule"
            case recurrence = "habit_recurrence_days"
        }
        
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(UUID.self, forKey: .id)
            title = try container.decodeIfPresent(String.self, forKey: .title)
            frequency_type = try container.decodeIfPresent(String.self, forKey: .frequency_type)
            
            if let scheduleArray = try? container.decode([[String: String]].self, forKey: .schedule),
               let first = scheduleArray.first {
                fromTime = first["from_time"]
                toTime = first["to_time"]
            } else {
                fromTime = nil
                toTime = nil
            }
            
            struct RecurrenceRow: Decodable { let dow: Int }
            if let recurrenceArray = try? container.decode([RecurrenceRow].self, forKey: .recurrence) {
                recurrenceDays = recurrenceArray.map { $0.dow }
            } else {
                recurrenceDays = []
            }
        }
    }
}

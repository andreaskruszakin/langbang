import Foundation

/// Schedule habit handling for RetroactiveCompletionService.
extension RetroactiveCompletionService {
    
    // MARK: - Schedule Habit Completion
    
    /// Find and complete schedule habits that ended while app was closed.
    func findAndCompleteMissedScheduleHabits(userId: UUID) async throws -> CompletionResults {
        var results = CompletionResults()
        let scheduleHabits = try await fetchScheduleHabits(userId: userId)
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
    
    private func fetchScheduleHabits(userId: UUID) async throws -> [ScheduleHabitRow] {
        let res = try await client
            .from("habits")
            .select("id,title,frequency_type,timezone,habit_schedule(from_time,to_time),habit_recurrence_days(dow)")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("habit_type", value: "schedule")
            .execute()
        
        #if DEBUG
        if let jsonString = String(data: res.data, encoding: .utf8) {
            print("⏰ [RetroComplete] Raw schedule habits response: \(jsonString.prefix(500))")
        }
        #endif
        
        return try JSONDecoder.tv().decode([ScheduleHabitRow].self, from: res.data)
    }
    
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
            #if DEBUG
            print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): No occurrence, will create and complete")
            #endif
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
            #if DEBUG
            print("⏰ [RetroComplete] \(habitId.uuidString.prefix(8)): Already completed=\(prog.completed ?? false) skipped=\(prog.is_skipped ?? false)")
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
        struct Params: Encodable {
            let p_habit_id: String
            let p_day_key: String
            let p_value: Double
            let p_unit: String
            let p_completed: Bool
        }
        
        let params = Params(
            p_habit_id: habitId.uuidString.lowercased(),
            p_day_key: dayKey,
            p_value: 100,
            p_unit: "percent",
            p_completed: true
        )
        
        _ = try await client.rpc("upsert_habit_progress", params: params).execute()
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

// MARK: - Schedule Habit Model

extension RetroactiveCompletionService {
    /// Model for schedule habit data from Supabase.
    struct ScheduleHabitRow: Decodable {
        let id: UUID
        let title: String?
        let frequency_type: String?
        let timezone: String?
        let fromTime: String?
        let toTime: String?
        let recurrenceDays: [Int]
        
        enum CodingKeys: String, CodingKey {
            case id, title, frequency_type, timezone
            case schedule = "habit_schedule"
            case recurrence = "habit_recurrence_days"
        }
        
        /// Nested schedule model matching Supabase embedded select format
        struct ScheduleEntry: Decodable {
            let from_time: String
            let to_time: String
        }
        
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(UUID.self, forKey: .id)
            title = try container.decodeIfPresent(String.self, forKey: .title)
            frequency_type = try container.decodeIfPresent(String.self, forKey: .frequency_type)
            timezone = try container.decodeIfPresent(String.self, forKey: .timezone)
            
            // Try array of typed schedule entries (Supabase embedded select format)
            if let scheduleArray = try? container.decode([ScheduleEntry].self, forKey: .schedule),
               let first = scheduleArray.first {
                fromTime = first.from_time
                toTime = first.to_time
            }
            // Try single object (one-to-one relationship)
            else if let schedule = try? container.decode(ScheduleEntry.self, forKey: .schedule) {
                fromTime = schedule.from_time
                toTime = schedule.to_time
            }
            // Fallback: try dictionary format
            else if let scheduleArray = try? container.decode([[String: String]].self, forKey: .schedule),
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

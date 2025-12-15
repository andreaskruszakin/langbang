import Foundation
import Supabase

/// Service to retroactively complete scheduled habits that ended while the app was closed.
/// On app launch, checks past days for schedule habits that should have auto-completed.
final class ScheduleRetroactiveCompletionService {
    static let shared = ScheduleRetroactiveCompletionService()
    
    private let client: SupabaseClient
    private var hasRunThisSession = false
    
    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
    }
    
    /// Check and complete any past schedule habits that missed their auto-completion.
    /// Call this once on app launch.
    func completeMissedScheduleHabits() async {
        // Only run once per app session to avoid duplicate work
        guard !hasRunThisSession else { return }
        hasRunThisSession = true
        
        guard let userId = getCurrentUserId() else {
            #if DEBUG
            print("⏰ [RetroComplete] Not authenticated, skipping")
            #endif
            return
        }
        
        do {
            let completedCount = try await findAndCompleteMissedHabits(userId: userId)
            #if DEBUG
            if completedCount > 0 {
                print("✅ [RetroComplete] Retroactively completed \(completedCount) past schedule habit(s)")
            } else {
                print("⏰ [RetroComplete] No missed schedule habits to complete")
            }
            #endif
        } catch {
            #if DEBUG
            print("❌ [RetroComplete] Error: \(error.localizedDescription)")
            #endif
        }
    }
    
    private func getCurrentUserId() -> UUID? {
        guard let idStr = UserDefaults.standard.string(forKey: "currentUserId"),
              let uuid = UUID(uuidString: idStr) else { return nil }
        return uuid
    }
    
    // MARK: - Core Logic
    
    private func findAndCompleteMissedHabits(userId: UUID) async throws -> Int {
        // 1. Fetch schedule habits for this user
        let scheduleHabits = try await fetchScheduleHabits(userId: userId)
        guard !scheduleHabits.isEmpty else { return 0 }
        
        #if DEBUG
        print("⏰ [RetroComplete] Found \(scheduleHabits.count) schedule habit(s) to check")
        #endif
        
        // 2. Check the last 7 days for missed completions
        var completedCount = 0
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        for daysAgo in 1...7 {
            guard let pastDate = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            let dayKey = pastDate.tv_dayKey()
            
            for habit in scheduleHabits {
                // Check if this habit was scheduled for this day
                guard isHabitScheduledFor(habit: habit, date: pastDate) else { continue }
                
                // Check if there's an uncompleted occurrence for this day that should have been completed
                let shouldComplete = try await shouldAutoComplete(
                    habitId: habit.id,
                    dayKey: dayKey,
                    scheduleFromTime: habit.fromTime,
                    scheduleToTime: habit.toTime,
                    pastDate: pastDate
                )
                
                if shouldComplete {
                    #if DEBUG
                    print("⏰ [RetroComplete] Completing \(habit.title ?? "Unknown") for \(dayKey)")
                    #endif
                    try await completeHabitForDay(habitId: habit.id, dayKey: dayKey)
                    completedCount += 1
                }
            }
        }
        
        return completedCount
    }
    
    // MARK: - Helpers
    
    private struct ScheduleHabitRow: Decodable {
        let id: UUID
        let title: String?
        let frequency_type: String?
        let fromTime: String?
        let toTime: String?
        
        enum CodingKeys: String, CodingKey {
            case id, title, frequency_type
            case schedule = "habit_schedule"
        }
        
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(UUID.self, forKey: .id)
            title = try container.decodeIfPresent(String.self, forKey: .title)
            frequency_type = try container.decodeIfPresent(String.self, forKey: .frequency_type)
            
            // Parse nested habit_schedule.from_time and to_time
            if let scheduleArray = try? container.decode([[String: String]].self, forKey: .schedule),
               let first = scheduleArray.first {
                fromTime = first["from_time"]
                toTime = first["to_time"]
            } else {
                fromTime = nil
                toTime = nil
            }
        }
    }
    
    private func fetchScheduleHabits(userId: UUID) async throws -> [ScheduleHabitRow] {
        let res = try await client
            .from("habits")
            .select("id,title,frequency_type,habit_schedule(from_time,to_time)")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("habit_type", value: "schedule")
            .eq("is_archived", value: false)
            .execute()
        
        return try JSONDecoder.tv().decode([ScheduleHabitRow].self, from: res.data)
    }
    
    private func isHabitScheduledFor(habit: ScheduleHabitRow, date: Date) -> Bool {
        // For daily habits, always scheduled
        if habit.frequency_type == "daily" {
            return true
        }
        
        // TODO: For weekly habits, check recurrence days
        // For now, assume all schedule habits are daily
        return true
    }
    
    private func shouldAutoComplete(habitId: UUID, dayKey: String, scheduleFromTime: String?, scheduleToTime: String?, pastDate: Date) async throws -> Bool {
        // 1. Check if occurrence exists and is not completed
        struct OccurrenceRow: Decodable {
            let id: UUID
            let start_at: Date?
            let end_at: Date?
        }
        
        struct ProgressRow: Decodable {
            let completed: Bool?
        }
        
        let occRes = try await client
            .from("habit_occurrences")
            .select("id,start_at,end_at")
            .eq("habit_id", value: habitId.uuidString.lowercased())
            .eq("day_key", value: dayKey)
            .limit(1)
            .execute()
        
        let occurrences = try JSONDecoder.tv().decode([OccurrenceRow].self, from: occRes.data)
        guard let occ = occurrences.first else {
            // No occurrence = habit wasn't started that day, don't auto-complete
            return false
        }
        
        // 2. Check if already completed
        let progRes = try await client
            .from("habit_progress")
            .select("completed")
            .eq("occurrence_id", value: occ.id.uuidString.lowercased())
            .limit(1)
            .execute()
        
        let progRows = try JSONDecoder.tv().decode([ProgressRow].self, from: progRes.data)
        if let prog = progRows.first, prog.completed == true {
            // Already completed
            return false
        }
        
        // 3. Check if the schedule end time has passed
        // Use the occurrence's end_at if available, otherwise calculate from schedule
        if let endAt = occ.end_at, endAt < Date() {
            return true
        }
        
        // If no end_at on occurrence, check the schedule's to_time
        if let fromTime = scheduleFromTime, let toTime = scheduleToTime {
            let endDate = dateFromTimeString(toTime, on: pastDate, fromTime: fromTime)
            if let endDate = endDate, endDate < Date() {
                return true
            }
        } else if let toTime = scheduleToTime {
            // Fallback if no fromTime (assume same day)
            let endDate = dateFromTimeString(toTime, on: pastDate, fromTime: nil)
            if let endDate = endDate, endDate < Date() {
                return true
            }
        }
        
        return false
    }
    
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
        
        // Check if this is an overnight schedule (to_time < from_time)
        if let fromTimeStr = fromTime, let fromTimeDate = formatter.date(from: fromTimeStr) {
            let fromComponents = calendar.dateComponents([.hour, .minute], from: fromTimeDate)
            let toComponents = calendar.dateComponents([.hour, .minute], from: time)
            
            let fromMinutes = (fromComponents.hour ?? 0) * 60 + (fromComponents.minute ?? 0)
            let toMinutes = (toComponents.hour ?? 0) * 60 + (toComponents.minute ?? 0)
            
            // If to_time is earlier than from_time, it spans midnight
            if toMinutes < fromMinutes {
                result = calendar.date(byAdding: .day, value: 1, to: result) ?? result
            }
        }
        
        return result
    }
    
    private func completeHabitForDay(habitId: UUID, dayKey: String) async throws {
        // Use the existing RPC to complete the habit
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
    
    /// Reset the session flag (useful for testing or when user logs out)
    func reset() {
        hasRunThisSession = false
    }
}

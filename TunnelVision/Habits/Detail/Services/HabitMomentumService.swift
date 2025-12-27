import Foundation
import Supabase

// MARK: - HabitMomentumService

/// Service for calculating habit momentum (consecutive day streak with penalties)
final class HabitMomentumService {
    private let client: SupabaseClient
    
    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
    }
    
    // MARK: - Load Momentum
    
    /// Calculate momentum for a habit based on completion history
    /// - Completed days: +1
    /// - Skipped days: 0 (neutral - acknowledged skip, no penalty)
    /// - Missed days (not completed, not skipped): -1
    func loadMomentum(habitId: UUID) async throws -> Int {
        let habitIdStr = habitId.uuidString.lowercased()
        
        // Fetch required data in parallel
        let (habit, recurrenceRows, completedRows, skippedRows) = try await fetchMomentumData(habitIdStr: habitIdStr)
        
        // Get scheduled days
        let scheduledDays = getScheduledDays(frequencyType: habit.frequencyType, recurrenceRows: recurrenceRows)
        
        #if DEBUG
        print("🔍 [Momentum] frequency_type: \(habit.frequencyType ?? "nil")")
        print("🔍 [Momentum] scheduledDays: \(scheduledDays)")
        #endif
        
        // Get completed and skipped day keys
        let completedDays = Set(completedRows.map(\.dayKey))
        let skippedDays = Set(skippedRows.map(\.dayKey))
        
        // Parse creation date
        guard let createdAt = parseCreatedAt(habit.createdAt) else {
            #if DEBUG
            print("⚠️ [Momentum] Failed to parse created_at: \(habit.createdAt)")
            #endif
            return 0
        }
        
        // Calculate momentum
        return calculateMomentum(
            createdAt: createdAt,
            scheduledDays: scheduledDays,
            completedDays: completedDays,
            skippedDays: skippedDays
        )
    }
    
    // MARK: - Private Types
    
    private struct HabitData {
        let createdAt: String
        let frequencyType: String?
    }
    
    private struct RecurrenceData {
        let dow: Int
    }
    
    private struct DayKeyData {
        let dayKey: String
    }
    
    // MARK: - Data Fetching
    
    private func fetchMomentumData(habitIdStr: String) async throws -> (HabitData, [RecurrenceData], [DayKeyData], [DayKeyData]) {
        struct HabitRow: Decodable { let created_at: String; let frequency_type: String? }
        struct RecurrenceRow: Decodable { let dow: Int }
        struct DayKeyRow: Decodable { let day_key: String }
        
        async let habitRes = client.from("habits")
            .select("created_at,frequency_type")
            .eq("id", value: habitIdStr)
            .single()
            .execute()
        
        async let recurrenceRes = client.from("habit_recurrence_days")
            .select("dow")
            .eq("habit_id", value: habitIdStr)
            .execute()
        
        async let completedRes = client.from("v_habits_in_progress")
            .select("day_key")
            .eq("habit_id", value: habitIdStr)
            .eq("completed", value: true)
            .execute()
        
        // Also fetch skipped days - these should be neutral (no penalty)
        async let skippedRes = client.from("v_habits_in_progress")
            .select("day_key")
            .eq("habit_id", value: habitIdStr)
            .eq("is_skipped", value: true)
            .execute()
        
        let (habitData, recurrenceData, completedData, skippedData) = try await (habitRes, recurrenceRes, completedRes, skippedRes)
        
        let habit = try JSONDecoder.tv().decode(HabitRow.self, from: habitData.data)
        let recurrenceRows = try JSONDecoder.tv().decode([RecurrenceRow].self, from: recurrenceData.data)
        let completedRows = try JSONDecoder.tv().decode([DayKeyRow].self, from: completedData.data)
        let skippedRows = try JSONDecoder.tv().decode([DayKeyRow].self, from: skippedData.data)
        
        return (
            HabitData(createdAt: habit.created_at, frequencyType: habit.frequency_type),
            recurrenceRows.map { RecurrenceData(dow: $0.dow) },
            completedRows.map { DayKeyData(dayKey: $0.day_key) },
            skippedRows.map { DayKeyData(dayKey: $0.day_key) }
        )
    }
    
    // MARK: - Scheduled Days
    
    private func getScheduledDays(frequencyType: String?, recurrenceRows: [RecurrenceData]) -> Set<Int> {
        if frequencyType == "daily" || recurrenceRows.isEmpty {
            return Set(1...7)
        }
        return Set(recurrenceRows.map(\.dow))
    }
    
    // MARK: - Date Parsing
    
    private func parseCreatedAt(_ createdAtString: String) -> Date? {
        let isoFormatter = ISO8601DateFormatter()
        
        // Try with fractional seconds
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = isoFormatter.date(from: createdAtString) {
            return date
        }
        
        // Try without fractional seconds
        isoFormatter.formatOptions = [.withInternetDateTime]
        if let date = isoFormatter.date(from: createdAtString) {
            return date
        }
        
        // Try basic format
        let basicFormatter = DateFormatter()
        basicFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        basicFormatter.timeZone = TimeZone(identifier: "UTC")
        return basicFormatter.date(from: createdAtString)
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

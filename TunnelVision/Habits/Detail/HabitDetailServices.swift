import Foundation
import Supabase

// MARK: - Detail data contracts

struct HabitDetailMeta {
    let title: String
    let emoji: String
}

struct HabitScheduleWindow {
    let from: String
    let to: String
}

struct HabitTrackGoal {
    let value: Int
    let unit: String
}

protocol HabitDetailDataServiceType {
    func loadMeta(habitId: UUID) async throws -> HabitDetailMeta
    func loadSchedule(habitId: UUID) async throws -> HabitScheduleWindow?
    func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal?
    func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int>
    func loadCompletionsCount(habitId: UUID) async throws -> Int
    func loadMomentum(habitId: UUID) async throws -> Int
}

protocol HabitDetailProgressServiceType {
    func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance?
}

// MARK: - Supabase implementations

final class SupabaseHabitDetailDataService: HabitDetailDataServiceType {
    private let client: SupabaseClient

    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
    }

    func loadMeta(habitId: UUID) async throws -> HabitDetailMeta {
        let res = try await client
            .from("habits")
            .select("title,emoji")
            .eq("id", value: habitId.uuidString.lowercased())
            .single()
            .execute()

        struct Row: Decodable { let title: String?; let emoji: String? }
        let row = try JSONDecoder.tv().decode(Row.self, from: res.data)
        return HabitDetailMeta(
            title: row.title ?? "Habit",
            emoji: row.emoji ?? ""
        )
    }

    func loadSchedule(habitId: UUID) async throws -> HabitScheduleWindow? {
        do {
            let res = try await client
                .from("habit_schedule")
                .select("from_time,to_time")
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .single()
                .execute()

            struct Row: Decodable { let from_time: String?; let to_time: String? }
            let row = try JSONDecoder.tv().decode(Row.self, from: res.data)
            guard let from = row.from_time, let to = row.to_time else { return nil }
            return HabitScheduleWindow(from: from, to: to)
        } catch {
            // No schedule row found - return nil instead of throwing
            return nil
        }
    }

    func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal? {
        do {
            let res = try await client
                .from("habit_track_goal")
                .select("goal_value,goal_unit")
                .eq("habit_id", value: habitId.uuidString.lowercased())
                .single()
                .execute()

            struct Row: Decodable { let goal_value: Int?; let goal_unit: String? }
            let row = try JSONDecoder.tv().decode(Row.self, from: res.data)
            guard let value = row.goal_value else { return nil }
            let unit = (row.goal_unit?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? HabitUnit.times.rawValue
            return HabitTrackGoal(value: value, unit: unit)
        } catch {
            // No track goal row found - return nil instead of throwing
            return nil
        }
    }

    func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int> {
        // IMPORTANT: Use lowercase UUID to match PostgreSQL's normalization
        let habitIdStr = habitId.uuidString.lowercased()
        
        async let frequencyTask = client
            .from("habit_recurrences")
            .select("frequency")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()

        async let daysTask = client
            .from("habit_recurrence_days")
            .select("dow")
            .eq("habit_id", value: habitIdStr)
            .order("dow", ascending: true)
            .execute()

        let (freqRes, daysRes) = try await (frequencyTask, daysTask)

        struct FreqRow: Decodable { let frequency: String? }
        let freq = try? JSONDecoder.tv().decode([FreqRow].self, from: freqRes.data).first?.frequency

        struct DayRow: Decodable {
            let dow: Int?
            let dowString: String?

            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                dow = try? container.decodeIfPresent(Int.self, forKey: .dow)
                dowString = try? container.decodeIfPresent(String.self, forKey: .dow)
            }

            enum CodingKeys: String, CodingKey { case dow }

            var resolved: Int? {
                if let d = dow { return d }
                if let s = dowString, let v = Int(s) { return v }
                return nil
            }
        }
        let dayRows = try? JSONDecoder.tv().decode([DayRow].self, from: daysRes.data)
        let days = dayRows?.compactMap { $0.resolved } ?? []

        #if DEBUG
        print("📅 [HabitDetailDataService] loadRecurrenceDays for \(habitIdStr): days=\(days), freq=\(freq ?? "nil")")
        #endif

        if !days.isEmpty { return Set(days) }
        switch freq {
        case "daily": return Set(1...7)
        case "weekdays": return [1, 2, 3, 4, 5]
        case "weekends": return [6, 7]
        default:
#if DEBUG
            print("⚠️ [HabitDetailDataService] No recurrence rows/frequency; returning empty")
#endif
            return []
        }
    }
    
    func loadCompletionsCount(habitId: UUID) async throws -> Int {
        let habitIdStr = habitId.uuidString.lowercased()
        
        // Query v_habits_in_progress view which joins occurrences with progress
        let res = try await client
            .from("v_habits_in_progress")
            .select("day_key", head: false, count: .exact)
            .eq("habit_id", value: habitIdStr)
            .eq("completed", value: true)
            .execute()
        
        return res.count ?? 0
    }
    
    func loadMomentum(habitId: UUID) async throws -> Int {
        let habitIdStr = habitId.uuidString.lowercased()
        
        // 1. Fetch habit creation date, frequency type, and recurrence days
        struct HabitRow: Decodable { let created_at: String; let frequency_type: String? }
        struct RecurrenceRow: Decodable { let dow: Int }
        struct DayKeyRow: Decodable { let day_key: String }
        
        async let habitRes = client
            .from("habits")
            .select("created_at,frequency_type")
            .eq("id", value: habitIdStr)
            .single()
            .execute()
        
        async let recurrenceRes = client
            .from("habit_recurrence_days")
            .select("dow")
            .eq("habit_id", value: habitIdStr)
            .execute()
        
        async let completedRes = client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("habit_id", value: habitIdStr)
            .eq("completed", value: true)
            .execute()
        
        let (habitData, recurrenceData, completedData) = try await (habitRes, recurrenceRes, completedRes)
        
        #if DEBUG
        print("🔍 [Momentum] habitData: \(String(data: habitData.data, encoding: .utf8) ?? "nil")")
        print("🔍 [Momentum] recurrenceData: \(String(data: recurrenceData.data, encoding: .utf8) ?? "nil")")
        print("🔍 [Momentum] completedData: \(String(data: completedData.data, encoding: .utf8) ?? "nil")")
        #endif
        
        let habit = try JSONDecoder.tv().decode(HabitRow.self, from: habitData.data)
        let recurrenceRows = try JSONDecoder.tv().decode([RecurrenceRow].self, from: recurrenceData.data)
        let completedRows = try JSONDecoder.tv().decode([DayKeyRow].self, from: completedData.data)
        
        // Get scheduled days of week (1=Mon...7=Sun in ISO format)
        // For "daily" frequency, all 7 days are scheduled (no rows in habit_recurrence_days)
        let scheduledDays: Set<Int>
        if habit.frequency_type == "daily" || recurrenceRows.isEmpty {
            // Daily habits are scheduled every day (1=Mon through 7=Sun)
            scheduledDays = Set([1, 2, 3, 4, 5, 6, 7])
        } else {
            scheduledDays = Set(recurrenceRows.map(\.dow))
        }
        
        #if DEBUG
        print("🔍 [Momentum] frequency_type: \(habit.frequency_type ?? "nil")")
        print("🔍 [Momentum] scheduledDays: \(scheduledDays)")
        #endif
        
        // Get completed day keys
        let completedDays = Set(completedRows.map(\.day_key))
        
        #if DEBUG
        print("🔍 [Momentum] completedDays: \(completedDays)")
        print("🔍 [Momentum] created_at raw: \(habit.created_at)")
        #endif
        
        // Parse habit creation date - try multiple formats
        var createdAt: Date?
        
        // Try with fractional seconds
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        createdAt = isoFormatter.date(from: habit.created_at)
        
        // Try without fractional seconds
        if createdAt == nil {
            isoFormatter.formatOptions = [.withInternetDateTime]
            createdAt = isoFormatter.date(from: habit.created_at)
        }
        
        // Try basic format
        if createdAt == nil {
            let basicFormatter = DateFormatter()
            basicFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
            basicFormatter.timeZone = TimeZone(identifier: "UTC")
            createdAt = basicFormatter.date(from: habit.created_at)
        }
        
        guard let createdAt = createdAt else {
            #if DEBUG
            print("⚠️ [Momentum] Failed to parse created_at: \(habit.created_at)")
            #endif
            return 0
        }
        
        #if DEBUG
        print("🔍 [Momentum] parsed createdAt: \(createdAt)")
        #endif
        
        // Use same timezone as the rest of the app (local timezone)
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "yyyy-MM-dd"
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.timeZone = .current
        
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = .current
        
        // Helper: Convert Swift weekday (1=Sun...7=Sat) to ISO (1=Mon...7=Sun)
        func swiftWeekdayToISO(_ swiftWeekday: Int) -> Int {
            return swiftWeekday == 1 ? 7 : swiftWeekday - 1
        }
        
        // 2. Walk from creation date to yesterday (don't penalize today yet)
        // Use local timezone midnight (same as day key generation)
        let startOfCreatedAt = calendar.startOfDay(for: createdAt)
        var cursor = startOfCreatedAt
        let todayStart = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? Date()
        let today = todayStart
        
        #if DEBUG
        print("🔍 [Momentum] cursor start: \(dayFormatter.string(from: cursor))")
        print("🔍 [Momentum] yesterday: \(dayFormatter.string(from: yesterday))")
        print("🔍 [Momentum] today: \(dayFormatter.string(from: today))")
        #endif
        
        var momentum = 0
        var daysChecked = 0
        var daysMatched = 0
        var daysCompleted = 0
        var daysMissed = 0
        
        while cursor <= yesterday {
            let swiftWeekday = calendar.component(.weekday, from: cursor)
            let isoDow = swiftWeekdayToISO(swiftWeekday)
            
            daysChecked += 1
            
            if scheduledDays.contains(isoDow) {
                daysMatched += 1
                let dayKey = dayFormatter.string(from: cursor)
                if completedDays.contains(dayKey) {
                    momentum += 1
                    daysCompleted += 1
                } else {
                    // Reset to 0 if would go negative (no debt accumulation)
                    // This ensures completing after inactivity starts fresh at 1
                    momentum = max(0, momentum - 1)
                    daysMissed += 1
                }
            }
            
            cursor = calendar.date(byAdding: .day, value: 1, to: cursor) ?? cursor
        }
        
        // 3. Check today: only add if completed (don't penalize if not yet done)
        let todaySwiftWeekday = calendar.component(.weekday, from: today)
        let todayIsoDow = swiftWeekdayToISO(todaySwiftWeekday)
        if scheduledDays.contains(todayIsoDow) {
            let todayKey = dayFormatter.string(from: today)
            if completedDays.contains(todayKey) {
                momentum += 1
                daysCompleted += 1
            }
        }
        
        #if DEBUG
        print("🔍 [Momentum] daysChecked=\(daysChecked) daysMatched=\(daysMatched) completed=\(daysCompleted) missed=\(daysMissed) momentum=\(momentum)")
        #endif
        
        return momentum
    }
}

final class SupabaseHabitDetailProgressService: HabitDetailProgressServiceType {
    private let feed: SupabaseHabitsFeedService

    init(feed: SupabaseHabitsFeedService = .shared) {
        self.feed = feed
    }

    func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance? {
        let bundle = try await feed.loadDay(date: date)
        let combined = bundle.now + bundle.upcoming + bundle.completed + bundle.skipped
        return combined.first { $0.id == habitId }
    }
}

import Foundation
import Supabase

// MARK: - Data Contracts

/// Habit metadata (title and emoji)
struct HabitDetailMeta {
    let title: String
    let emoji: String
}

/// Schedule time window
struct HabitScheduleWindow {
    let from: String
    let to: String
}

/// Track habit goal
struct HabitTrackGoal {
    let value: Int
    let unit: String
}

// MARK: - Protocols

/// Protocol for loading habit detail data
protocol HabitDetailDataServiceType {
    func loadMeta(habitId: UUID) async throws -> HabitDetailMeta
    func loadSchedule(habitId: UUID) async throws -> HabitScheduleWindow?
    func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal?
    func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int>
    func loadCompletionsCount(habitId: UUID) async throws -> Int
    func loadMomentum(habitId: UUID) async throws -> Int
}

/// Protocol for loading progress snapshots
protocol HabitDetailProgressServiceType {
    func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance?
}

// MARK: - SupabaseHabitDetailDataService

/// Supabase implementation of habit detail data service
final class SupabaseHabitDetailDataService: HabitDetailDataServiceType {
    private let client: SupabaseClient
    private let momentumService: HabitMomentumService
    
    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
        self.momentumService = HabitMomentumService(client: client)
    }
    
    // MARK: - Load Meta
    
    func loadMeta(habitId: UUID) async throws -> HabitDetailMeta {
        let res = try await client
            .from("habits")
            .select("title,emoji")
            .eq("id", value: habitId.uuidString.lowercased())
            .single()
            .execute()
        
        struct Row: Decodable { let title: String?; let emoji: String? }
        let row = try JSONDecoder.tv().decode(Row.self, from: res.data)
        return HabitDetailMeta(title: row.title ?? "Habit", emoji: row.emoji ?? "")
    }
    
    // MARK: - Load Schedule
    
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
            return nil
        }
    }
    
    // MARK: - Load Track Goal
    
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
            var unit = HabitUnit.times.rawValue
            if let goalUnit = row.goal_unit?.trimmingCharacters(in: .whitespacesAndNewlines),
               !goalUnit.isEmpty {
                unit = goalUnit
            }
            return HabitTrackGoal(value: value, unit: unit)
        } catch {
            return nil
        }
    }
    
    // MARK: - Load Recurrence Days
    
    func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int> {
        let habitIdStr = habitId.uuidString.lowercased()
        
        async let frequencyTask = client.from("habit_recurrences")
            .select("frequency")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()
        
        async let daysTask = client.from("habit_recurrence_days")
            .select("dow")
            .eq("habit_id", value: habitIdStr)
            .order("dow", ascending: true)
            .execute()
        
        let (freqRes, daysRes) = try await (frequencyTask, daysTask)
        
        struct FreqRow: Decodable { let frequency: String? }
        let freq = try? JSONDecoder.tv().decode([FreqRow].self, from: freqRes.data).first?.frequency
        
        let days = try parseRecurrenceDays(from: daysRes.data)
        
        #if DEBUG
        print("📅 [HabitDetailDataService] loadRecurrenceDays for \(habitIdStr): days=\(days), freq=\(freq ?? "nil")")
        #endif
        
        if !days.isEmpty { return Set(days) }
        
        switch freq {
        case "daily": return Set(1...7)
        case "weekdays": return [1, 2, 3, 4, 5]
        case "weekends": return [6, 7]
        default: return []
        }
    }
    
    private func parseRecurrenceDays(from data: Data) throws -> [Int] {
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
        
        let dayRows = try? JSONDecoder.tv().decode([DayRow].self, from: data)
        return dayRows?.compactMap { $0.resolved } ?? []
    }
    
    // MARK: - Load Completions Count
    
    func loadCompletionsCount(habitId: UUID) async throws -> Int {
        let habitIdStr = habitId.uuidString.lowercased()
        
        let res = try await client
            .from("v_habits_in_progress")
            .select("day_key", head: false, count: .exact)
            .eq("habit_id", value: habitIdStr)
            .eq("completed", value: true)
            .execute()
        
        return res.count ?? 0
    }
    
    // MARK: - Load Momentum
    
    func loadMomentum(habitId: UUID) async throws -> Int {
        try await momentumService.loadMomentum(habitId: habitId)
    }
}

// MARK: - SupabaseHabitDetailProgressService

/// Supabase implementation of progress snapshot service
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

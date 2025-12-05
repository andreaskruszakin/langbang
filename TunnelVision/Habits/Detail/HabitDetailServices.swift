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
    }

    func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal? {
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
}

final class SupabaseHabitDetailProgressService: HabitDetailProgressServiceType {
    private let feed: SupabaseHabitsFeedService

    init(feed: SupabaseHabitsFeedService = .shared) {
        self.feed = feed
    }

    func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance? {
        let bundle = try await feed.loadDay(date: date)
        let combined = bundle.now + bundle.upcoming + bundle.completed
        return combined.first { $0.id == habitId }
    }
}

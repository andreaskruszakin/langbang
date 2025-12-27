import Foundation
import Supabase

// MARK: - Protocol

protocol HabitRecurrenceMetaServiceType {
    func getOrFetch(userId: UUID) async throws -> RecurrenceData
    func defaultDays(for frequency: DBFrequencyType) -> [Int16]
    func weekdayForDayKey(_ key: String) -> Int16?
    func clearCache() async
}

// MARK: - Data types

struct HabitRecurrenceMeta {
    let id: UUID
    let frequency: DBFrequencyType
    let firstDayKey: String?
}

struct RecurrenceData {
    let metas: [HabitRecurrenceMeta]
    let daysMap: [UUID: [Int16]]
    let allowedDays: [UUID: Set<Int16>]
}

// MARK: - Implementation

final class HabitRecurrenceMetaService: HabitRecurrenceMetaServiceType {
    private let client: SupabaseClient
    private let cache = RecurrenceCache()
    private let calendar = Date.tv_calendar

    init(client: SupabaseClient = SupabaseManager.shared.client) {
        self.client = client
    }

    func getOrFetch(userId: UUID) async throws -> RecurrenceData {
        if let cached = await cache.get(userId: userId) {
            return cached
        }
        let metas = try await fetchMetas(userId: userId)
        let daysMap = try await fetchRecurrenceDaysMap(habitIds: metas.map(\.id))

        var allowedDays: [UUID: Set<Int16>] = [:]
        for meta in metas {
            let explicit = daysMap[meta.id] ?? []
            let days = explicit.isEmpty ? defaultDays(for: meta.frequency) : explicit
            allowedDays[meta.id] = Set(days)
        }

        let data = RecurrenceData(metas: metas, daysMap: daysMap, allowedDays: allowedDays)
        await cache.set(userId: userId, data: data)
        return data
    }

    func defaultDays(for frequency: DBFrequencyType) -> [Int16] {
        switch frequency {
        case .weekdays: return [1, 2, 3, 4, 5]
        case .weekends: return [6, 7]
        default: return Array(1...7).map(Int16.init)
        }
    }

    func weekdayForDayKey(_ key: String) -> Int16? {
        guard Self.isValidDayKey(key) else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: key) else { return nil }
        let weekday = calendar.component(.weekday, from: date) // 1=Sun ... 7=Sat
        let iso = (weekday == 1) ? 7 : weekday - 1             // 1=Mon ... 7=Sun
        return Int16(iso)
    }

    func clearCache() async {
        await cache.clear()
    }

    // MARK: - Private

    private func fetchMetas(userId: UUID) async throws -> [HabitRecurrenceMeta] {
        let res = try await client
            .from("habits")
            .select("id,frequency_type,created_at")
            .eq("user_id", value: userId.uuidString)
            .execute()
        struct Row: Decodable {
            let id: UUID
            let frequency_type: DBFrequencyType
            let created_at: Date?
        }
        let dec = JSONDecoder.tv()
        let arr = try dec.decode([Row].self, from: res.data)
        return arr.map { row in
            let firstKey = row.created_at.map { $0.tv_dayKey() }
            return HabitRecurrenceMeta(id: row.id, frequency: row.frequency_type, firstDayKey: firstKey)
        }
    }

    private func fetchRecurrenceDaysMap(habitIds: [UUID]) async throws -> [UUID: [Int16]] {
        guard !habitIds.isEmpty else { return [:] }
        let res = try await client
            .from("habit_recurrence_days")
            .select("habit_id,dow")
            .in("habit_id", values: habitIds.map { $0.uuidString })
            .execute()
        struct Row: Decodable { let habit_id: UUID; let dow: Int16 }
        let arr = try JSONDecoder.tv().decode([Row].self, from: res.data)
        var map: [UUID: [Int16]] = [:]
        for row in arr { map[row.habit_id, default: []].append(row.dow) }
        return map
    }

    private static func isValidDayKey(_ key: String) -> Bool {
        key.count == 10 && key.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
    }
}

// MARK: - Cache actor

private actor RecurrenceCache {
    private struct Entry {
        let data: RecurrenceData
        let cachedAt: Date
    }

    private var storage: [UUID: Entry] = [:]
    private let ttl: TimeInterval = 30

    func get(userId: UUID) -> RecurrenceData? {
        guard let entry = storage[userId],
              Date().timeIntervalSince(entry.cachedAt) < ttl else { return nil }
        return entry.data
    }

    func set(userId: UUID, data: RecurrenceData) {
        storage[userId] = Entry(data: data, cachedAt: Date())
    }

    func clear() { storage.removeAll() }
}

import Foundation

// MARK: - Protocol

public protocol HabitRecurrenceMetaServiceType: Sendable {
    func getOrFetch(userId: UUID) async throws -> RecurrenceData
    func defaultDays(for frequency: FrequencyType) -> [Int16]
    func weekdayForDayKey(_ key: String) -> Int16?
    func clearCache() async
}

// MARK: - Data types

public struct HabitRecurrenceMeta: Sendable {
    public let id: UUID
    public let frequency: FrequencyType
    public let firstDayKey: String?
    
    public init(id: UUID, frequency: FrequencyType, firstDayKey: String?) {
        self.id = id
        self.frequency = frequency
        self.firstDayKey = firstDayKey
    }
}

public struct RecurrenceData: Sendable {
    public let metas: [HabitRecurrenceMeta]
    public let daysMap: [UUID: [Int16]]
    public let allowedDays: [UUID: Set<Int16>]
    
    public init(metas: [HabitRecurrenceMeta], daysMap: [UUID: [Int16]], allowedDays: [UUID: Set<Int16>]) {
        self.metas = metas
        self.daysMap = daysMap
        self.allowedDays = allowedDays
    }
}

// MARK: - Implementation

public final class HabitRecurrenceMetaService: HabitRecurrenceMetaServiceType, @unchecked Sendable {
    private let habitSummaryRepository: HabitSummaryRepositoryProtocol
    private let cache = RecurrenceCache()
    private let calendar = Date.tv_calendar

    public init(habitSummaryRepository: HabitSummaryRepositoryProtocol) {
        self.habitSummaryRepository = habitSummaryRepository
    }

    public func getOrFetch(userId: UUID) async throws -> RecurrenceData {
        if let cached = await cache.get(userId: userId) {
            return cached
        }
        
        let habits = try await self.habitSummaryRepository.fetchHabitSummaries(userId: userId)
        
        let metas = habits.map { h in
            HabitRecurrenceMeta(id: h.id, frequency: h.recurrenceFrequency, firstDayKey: h.createdAt.tv_dayKey())
        }
        
        var daysMap: [UUID: [Int16]] = [:]
        for h in habits {
            daysMap[h.id] = h.recurrenceDays.sorted()
        }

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

    public func defaultDays(for frequency: FrequencyType) -> [Int16] {
        switch frequency {
        case .weekdays: return [1, 2, 3, 4, 5]
        case .weekends: return [6, 7]
        default: return Array(1...7).map(Int16.init)
        }
    }

    public func weekdayForDayKey(_ key: String) -> Int16? {
        guard Self.isValidDayKey(key) else { return nil }
        guard let date = key.dayKeyToDate() else { return nil }
        let weekday = calendar.component(.weekday, from: date) // 1=Sun ... 7=Sat
        let iso = (weekday == 1) ? 7 : weekday - 1             // 1=Mon ... 7=Sun
        return Int16(iso)
    }

    public func clearCache() async {
        await cache.clear()
    }

    // MARK: - Private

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

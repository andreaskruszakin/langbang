import Foundation

// MARK: - Repository Protocol

@MainActor
public protocol HabitFeedRepository: Sendable {
    func loadDay(date: Date) async throws -> HabitDayBundle
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletionRecord
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func skip(habitId: UUID, on date: Date) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
    func clearCaches() async
}

public extension HabitFeedRepository {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        let bundle = try await loadDay(date: date)
        return (bundle, [])
    }
    
    // Backwards-compatible helpers without etag
    func start(habitId: UUID, date: Date) async throws {
        try await start(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    
    func complete(habitId: UUID, date: Date) async throws -> HabitCompletionRecord {
        try await complete(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    
    func uncomplete(habitId: UUID, date: Date) async throws {
        try await uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
    }

    func setTrackProgress(habitId: UUID, date: Date, ratio: Double) async throws {
        try await setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: nil)
    }
    
    // Default implementation for skip - repositories can override
    func skip(habitId: UUID, on date: Date) async throws {
        // Default: do nothing, override in implementations
    }
}

// Lightweight completion record for local/mock use
public struct HabitCompletionRecord: Codable, Sendable { public let id: UUID; public let habitId: UUID; public let dateKey: String; public let completedAt: Date }

// MARK: - Mock Implementation (seeded)

@MainActor
public final class MockHabitFeedRepository: HabitFeedRepository {
    private var store: [String: HabitDayBundle] = [:]
    private let calendar = Date.tv_calendar

    public init() { seed() }

    public func loadDay(date: Date) async throws -> HabitDayBundle {
        try await Task.sleep(nanoseconds: 120_000_000) // 120ms
        let key = date.tv_dayKey()
        if let bundle = store[key] { return bundle }
        // Fallback: synthesize empty bundle
        return HabitDayBundle(dateKey: key, now: [], upcoming: [], completed: [], skipped: [], windowStats: window(for: date))
    }

    public func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        let bundle = try await loadDay(date: date)
        let progresses = bundle.windowStats.keys.sorted().map { key -> DayProgress in
            let ratio = bundle.windowStats[key] ?? 0
            let total = 100
            let completed = Int((ratio * Double(total)).rounded())
            return DayProgress(dayKey: key, total: total, completed: completed)
        }
        return (bundle, progresses)
    }

    public func start(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        let key = date.tv_dayKey()
        guard var bundle = store[key] else { return }
        if let idx = bundle.upcoming.firstIndex(where: { $0.id == habitId }) {
            var item = bundle.upcoming.remove(at: idx)
            item.progress = progressReset(for: item)
            bundle.now.append(item)
            store[key] = bundle
        }
    }

    public func complete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws -> HabitCompletionRecord {
        let key = date.tv_dayKey()
        guard var bundle = store[key] else { return HabitCompletionRecord(id: UUID(), habitId: habitId, dateKey: key, completedAt: Date()) }
        if let idx = bundle.now.firstIndex(where: { $0.id == habitId }) {
            var item = bundle.now.remove(at: idx)
            item.completed = true
            item.progress = .reps(done: 1, total: 1)
            bundle.completed.append(item)
            store[key] = bundle
        }
        return HabitCompletionRecord(id: UUID(), habitId: habitId, dateKey: key, completedAt: Date())
    }
    
    public func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        let key = date.tv_dayKey()
        guard var bundle = store[key] else { return }
        if let idx = bundle.completed.firstIndex(where: { $0.id == habitId }) {
            var item = bundle.completed.remove(at: idx)
            item.completed = false
            item.progress = progressReset(for: item)
            bundle.upcoming.append(item)
            store[key] = bundle
        }
    }

    public func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date? = nil) async throws {
        let key = date.tv_dayKey()
        guard var bundle = store[key] else { return }

        func apply(_ item: inout HabitInstance) {
            guard item.type == .track else { return }
            if case .reps(_, let total) = item.progress {
                let clamped = max(0.0, min(1.0, ratio))
                let newDone = max(0, min(total, Int(round(clamped * Double(total)))))
                item.progress = .reps(done: newDone, total: total)
                item.completed = (newDone >= total)
            }
        }

        if let idx = bundle.now.firstIndex(where: { $0.id == habitId }) {
            var item = bundle.now[idx]
            apply(&item)
            bundle.now[idx] = item
        } else if let idx = bundle.upcoming.firstIndex(where: { $0.id == habitId }) {
            var item = bundle.upcoming[idx]
            apply(&item)
            bundle.upcoming[idx] = item
        } else if let idx = bundle.completed.firstIndex(where: { $0.id == habitId }) {
            var item = bundle.completed[idx]
            apply(&item)
            bundle.completed[idx] = item
        }

        store[key] = bundle
    }

    public func skip(habitId: UUID, on date: Date) async throws {
        let key = date.tv_dayKey()
        guard var bundle = store[key] else { return }
        
        if let idx = bundle.now.firstIndex(where: { $0.id == habitId }) {
            var item = bundle.now.remove(at: idx)
            item.skipped = true
            bundle.skipped.append(item)
            store[key] = bundle
        } else if let idx = bundle.upcoming.firstIndex(where: { $0.id == habitId }) {
            var item = bundle.upcoming.remove(at: idx)
            item.skipped = true
            bundle.skipped.append(item)
            store[key] = bundle
        }
    }

    public func clearCaches() async {
        store.removeAll()
    }

    // MARK: - Seed Data

    private func seed() {
        let today = Date().tv_midnightUTC()
        let key = today.tv_dayKey()
        let friends: [HabitFriend] = [
            .init(id: UUID(), name: "Ava", avatarURL: URL(string: "https://picsum.photos/seed/ava/64")),
            .init(id: UUID(), name: "Ben", avatarURL: URL(string: "https://picsum.photos/seed/ben/64"))
        ]

        let work = HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Work Time",
            emoji: "💻",
            type: .timer,
            startAt: calendar.date(byAdding: .hour, value: 0, to: today),
            endAt: calendar.date(byAdding: .hour, value: 8, to: today),
            progress: .time(total: 8*3600, remaining: 4*3600+20*60),
            completed: false,
            friends: friends
        )

        let water = HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Drink Water",
            emoji: "💧",
            type: .track,
            startAt: nil, endAt: nil,
            progress: .reps(done: 6, total: 8),
            completed: false,
            friends: friends
        )

        let meditation = HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Meditation",
            emoji: "🧘",
            type: .schedule,
            startAt: calendar.date(byAdding: .hour, value: 18, to: today),
            endAt: calendar.date(byAdding: .hour, value: 19, to: today),
            progress: .time(total: 90*60, remaining: 90*60),
            completed: false,
            friends: []
        )

        let completed = HabitInstance(
            id: UUID(),
            visionGroupId: nil,
            name: "Gym",
            emoji: "🏋🏻",
            type: .schedule,
            startAt: calendar.date(byAdding: .hour, value: 6, to: today),
            endAt: calendar.date(byAdding: .hour, value: 8, to: today),
            progress: .reps(done: 1, total: 1),
            completed: true,
            friends: friends
        )

        var bundle = HabitDayBundle(
            dateKey: key,
            now: [work, water],
            upcoming: [meditation],
            completed: [completed],
            windowStats: window(for: today)
        )
        // Ensure days after 'today' show 0 progress in window stats
        let all = window(for: today)
        var adjusted: [String: Double] = [:]
        for (k,v) in all { adjusted[k] = (k > key) ? 0 : v }
        bundle = HabitDayBundle(dateKey: key, now: bundle.now, upcoming: bundle.upcoming, completed: bundle.completed, windowStats: adjusted)
        store[key] = bundle
    }

    private func window(for date: Date) -> [String: Double] {
        // Anchor to Monday of the week for the input date so selecting different days in the same week
        // produces the exact same window ratios.
        var cal = calendar; cal.firstWeekday = 2 // Monday
        let startOfWeek: Date = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)) ?? date.tv_midnightUTC()
        let todayKey = Date().tv_midnightUTC().tv_dayKey()
        let ratios: [Double] = [0.15, 0.35, 0.6, 0.8, 0.4, 0.25, 0.1]
        var map: [String: Double] = [:]
        for i in 0..<7 {
            if let d = cal.date(byAdding: .day, value: i, to: startOfWeek) {
                let key = d.tv_dayKey()
                var r = ratios[i]
                if key > todayKey { r = 0 } // future days never filled
                map[key] = r
            }
        }
        return map
    }

    private func progressReset(for item: HabitInstance) -> HabitProgress {
        switch item.type {
        case .timer: return .time(total: 3600, remaining: 3600)
        case .track: return .reps(done: 0, total: 8)
        case .schedule: return .time(total: 60*60, remaining: 60*60)
        }
    }
}



import Foundation

// MARK: - Protocols


/// Queries for day/week data and stats.
protocol HabitQueryServiceType {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    func loadDayWithProgress(date: Date, forceRefresh: Bool) async throws -> (HabitDayBundle, [DayProgress])
    func loadActivityDays(from: Date, to: Date) async throws -> Set<String>
    func loadAllHabits() async throws -> [Habit]
    func refreshDayStreak(asOf date: Date) async throws -> Int
    func refreshTotalCompletedDays() async throws -> Int
    func dayStreak(asOf date: Date) async -> Int
    func totalCompletedDays() async -> Int
    func clearCaches() async
}

@MainActor
protocol HabitQueryCacheProviding {
    func cachedDayWithProgress(date: Date) -> (HabitDayBundle, [DayProgress])?
    var lastLoadWasStale: Bool { get }
}

extension HabitQueryServiceType {
    func loadDayWithProgress(date: Date, forceRefresh: Bool) async throws -> (HabitDayBundle, [DayProgress]) {
        try await loadDayWithProgress(date: date)
    }
}

/// Occurrence lifecycle operations.
public protocol OccurrenceServiceType {
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    @discardableResult
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
}

public extension OccurrenceServiceType {
    func start(habitId: UUID, date: Date) async throws {
        try await start(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    @discardableResult
    func complete(habitId: UUID, date: Date) async throws -> HabitCompletion {
        try await complete(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    func uncomplete(habitId: UUID, date: Date) async throws {
        try await uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double) async throws {
        try await setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: nil)
    }
}

// MARK: - Supabase-backed implementations


/// Adapter around HabitFeedRepository and Analytics for reads.
/// Also provides stats methods (merged from HabitStatsService).
final class SupabaseHabitQueryService: HabitQueryServiceType, HabitQueryService {
    private let feed: HabitFeedRepository
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        feed: HabitFeedRepository,
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.feed = feed
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
    }

    func fetchHabits() async throws -> [Habit] {
        try await loadAllHabits()
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        try await feed.loadDayWithProgress(date: date)
    }

    func loadActivityDays(from: Date, to: Date) async throws -> Set<String> {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return [] }
        let fromKey = from.toDayKey()
        let toKey = to.toDayKey()
        let completedDays = try await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: toKey).map(\.dayKey)
        let filteredDays = completedDays.filter { $0 >= fromKey && $0 <= toKey }
        return Set(filteredDays)
    }

    func loadAllHabits() async throws -> [Habit] {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return [] }
        return try await habitRepository.fetchHabits(userId: userId)
    }

    func refreshDayStreak(asOf date: Date) async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return 0 }
        let dayKey = date.tv_dayKey()
        let completedDays = Set(try await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: dayKey).map(\.dayKey))

        var streak = 0
        var cursor = date.tv_midnightUTC()
        let calendar = Date.tv_calendar

        while completedDays.contains(cursor.tv_dayKey()) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    func refreshTotalCompletedDays() async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return 0 }
        let dayKeys = try await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: nil).map(\.dayKey)
        return Set(dayKeys).count
    }

    func clearCaches() async {
        await feed.clearCaches()
    }
    
    // MARK: - Stats (non-throwing convenience methods)
    
    /// Non-throwing day streak refresh. Returns 0 on error.
    func dayStreak(asOf date: Date) async -> Int {
        (try? await refreshDayStreak(asOf: date)) ?? 0
    }
    
    /// Non-throwing total completed days refresh. Returns 0 on error.
    func totalCompletedDays() async -> Int {
        (try? await refreshTotalCompletedDays()) ?? 0
    }
}

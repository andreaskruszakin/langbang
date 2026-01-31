import Foundation

/// Adapter around HabitFeedRepository and Analytics for reads.
/// Also provides stats methods (merged from HabitStatsService).
public final class RemoteHabitQueryService: HabitQueryServiceType, HabitQueryService {
    private let feed: HabitFeedRepository
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    public init(
        feed: HabitFeedRepository,
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.feed = feed
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
    }

    public func fetchHabits() async throws -> [Habit] {
        try await loadAllHabits()
    }

    public func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        try await loadDayWithProgress(date: date, forceRefresh: false)
    }

    public func loadDayWithProgress(date: Date, forceRefresh: Bool) async throws -> (HabitDayBundle, [DayProgress]) {
        try await feed.loadDayWithProgress(date: date)
    }

    public func loadActivityDays(from: Date, to: Date) async throws -> Set<String> {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return [] }
        let fromKey = from.toDayKey()
        let toKey = to.toDayKey()
        let completedDays = try await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: toKey).map(\.dayKey)
        let filteredDays = completedDays.filter { $0 >= fromKey && $0 <= toKey }
        return Set(filteredDays)
    }

    public func loadAllHabits() async throws -> [Habit] {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return [] }
        return try await habitRepository.fetchHabits(userId: userId)
    }

    public func refreshDayStreak(asOf date: Date) async throws -> Int {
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

    public func refreshTotalCompletedDays() async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return 0 }
        let dayKeys = try await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: nil).map(\.dayKey)
        return Set(dayKeys).count
    }

    public func clearCaches() async {
        await feed.clearCaches()
    }
    
    // MARK: - Stats (non-throwing convenience methods)
    
    /// Non-throwing day streak refresh. Returns 0 on error.
    public func dayStreak(asOf date: Date) async -> Int {
        (try? await refreshDayStreak(asOf: date)) ?? 0
    }
    
    /// Non-throwing total completed days refresh. Returns 0 on error.
    public func totalCompletedDays() async -> Int {
        (try? await refreshTotalCompletedDays()) ?? 0
    }
}

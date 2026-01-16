import Foundation
import Supabase

// MARK: - Protocols


/// Queries for day/week data and stats.
protocol HabitQueryServiceType {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    func loadDayWithProgress(date: Date, forceRefresh: Bool) async throws -> (HabitDayBundle, [DayProgress])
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
protocol OccurrenceServiceType {
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    @discardableResult
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
}

extension OccurrenceServiceType {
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


/// Adapter around SupabaseHabitsFeedService and Analytics for reads.
/// Also provides stats methods (merged from HabitStatsService).
@MainActor
final class SupabaseHabitQueryService: HabitQueryServiceType {
    static let shared = SupabaseHabitQueryService()
    
    private let feed: SupabaseHabitsFeedService
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let analytics: AnalyticsServiceProtocol

    init(
        feed: SupabaseHabitsFeedService? = nil,
        habitRepository: HabitRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil,
        analytics: AnalyticsServiceProtocol? = nil
    ) {
        let supabase = SupabaseManager.shared
        self.feed = feed ?? .shared
        self.habitRepository = habitRepository ?? supabase.repositoryRegistry.habitRepository
        self.sessionProvider = sessionProvider ?? supabase.authStore
        
        if let analytics {
            self.analytics = analytics
        } else {
            self.analytics = AnalyticsService.shared
        }
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        try await feed.loadDayWithProgress(date: date)
    }

    func refreshDayStreak(asOf date: Date) async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return 0 }
        return max(0, try await analytics.dayStreak(for: userId, asOf: date))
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

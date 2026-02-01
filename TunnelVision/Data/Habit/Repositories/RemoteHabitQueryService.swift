import Foundation

/// Implementation of `HabitQueryServiceType` that coordinates between
/// the feed repository and the main habit repository.
@MainActor
public final class RemoteHabitQueryService: HabitQueryServiceType {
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
    
    // MARK: - HabitQueryServiceType
    
    public func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        return try await feed.loadDayWithProgress(date: date)
    }
    
    public func loadDayWithProgress(date: Date, forceRefresh: Bool) async throws -> (HabitDayBundle, [DayProgress]) {
        // For remote service, forceRefresh might trigger a cache bypass if implemented.
        return try await feed.loadDayWithProgress(date: date)
    }
    
    public func loadActivityDays(from: Date, to: Date) async throws -> Set<String> {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return [] }
        let startKey = from.tv_dayKey()
        let endKey = to.tv_dayKey()
        let occurrences = try await habitRepository.fetchHabitOccurrences(userId: userId, fromDayKey: startKey, toDayKey: endKey)
        return Set(occurrences.filter { $0.progress?.completed == true }.map { $0.dayKey })
    }
    
    public func loadAllHabits() async throws -> [Habit] {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return [] }
        return try await habitRepository.fetchHabits(userId: userId)
    }
    
    public func refreshDayStreak(asOf date: Date) async throws -> Int {
        // Implementation for calculating streak from occurrences
        return await dayStreak(asOf: date)
    }
    
    public func refreshTotalCompletedDays() async throws -> Int {
        return await totalCompletedDays()
    }
    
    public func dayStreak(asOf date: Date) async -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return 0 }
        // Fetch completions up to today and calculate streak
        let completions = (try? await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: date.tv_dayKey())) ?? []
        let dayKeys = Set(completions.map { $0.dayKey })
        
        var streak = 0
        var current = date.tv_dayKey()
        while dayKeys.contains(current) {
            streak += 1
            guard let prev = current.previousDayKey else { break }
            current = prev
        }
        return streak
    }
    
    public func totalCompletedDays() async -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return 0 }
        let completions = (try? await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: Date().tv_dayKey())) ?? []
        return Set(completions.map { $0.dayKey }).count
    }
    
    public func clearCaches() async {
        await feed.clearCaches()
    }
    
    // MARK: - HabitQueryService
    
    public func fetchHabits() async throws -> [Habit] {
        return try await loadAllHabits()
    }
}

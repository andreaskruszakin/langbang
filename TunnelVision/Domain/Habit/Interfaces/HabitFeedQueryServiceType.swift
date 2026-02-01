import Foundation

/// Internal service used by `HabitFeedRepositoryImpl` to perform specialized feed queries.
@MainActor
public protocol HabitFeedQueryServiceType: Sendable {
    /// Loads the habit feed bundle for a specific date, including progress data.
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    
    /// Clears any local caches maintained by the query service.
    func clearCaches() async
}

import Foundation

/// Internal service used by `HabitFeedRepository` to perform specialized feed queries.
@MainActor
public protocol HabitFeedQueryServiceProtocol: Sendable {
    /// Loads the habit feed bundle for a specific date, including progress data.
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    
    /// Clears any local caches maintained by the query service.
    func clearCaches() async
}

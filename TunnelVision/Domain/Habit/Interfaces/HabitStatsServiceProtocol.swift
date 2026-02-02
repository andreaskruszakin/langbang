import Foundation

public protocol HabitStatsServiceProtocol {
    /// Returns the number of consecutive days, up to and including `asOf`,
    /// during which the user has completed at least one habit. This is derived
    /// from the `v_habits_in_progress` view and mirrors the streak logic used
    /// in leaderboard/profile metrics.
    func dayStreak(for userId: UUID, asOf: Date) async throws -> Int
    func habitsDoneToday(for userId: UUID) async throws -> Int
}
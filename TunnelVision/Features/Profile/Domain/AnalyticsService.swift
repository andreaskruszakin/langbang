import Foundation

@MainActor
protocol AnalyticsServiceProtocol {
    /// Returns the number of consecutive days, up to and including `asOf`,
    /// during which the user has completed at least one habit. This is derived
    /// from the `v_habits_in_progress` view and mirrors the streak logic used
    /// in leaderboard/profile metrics.
    func dayStreak(for userId: UUID, asOf: Date) async throws -> Int
    func habitsDoneToday(for userId: UUID) async throws -> Int
}

@MainActor
final class AnalyticsService: AnalyticsServiceProtocol {
    static let shared = AnalyticsService(
        habitRepository: SupabaseManager.shared.repositoryRegistry.habitRepository
    )
    
    private let habitRepository: HabitRepositoryProtocol

    init(habitRepository: HabitRepositoryProtocol) {
        self.habitRepository = habitRepository
    }

    func dayStreak(for userId: UUID, asOf: Date) async throws -> Int {
        let dayKey = asOf.tv_dayKey()
        let completedDaysList = try await self.habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: dayKey).map(\.dayKey)
        let completedDays = Set(completedDaysList)

        // Walk backwards from `asOf` counting consecutive days with completions.
        var streak = 0
        var cursor = asOf.tv_midnightUTC()
        let calendar = Date.tv_calendar
        while true {
            let key = cursor.tv_dayKey()
            if completedDays.contains(key) {
                streak += 1
                guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
                cursor = prev
            } else {
                break
            }
        }
        return streak
    }

    func habitsDoneToday(for userId: UUID) async throws -> Int {
        return try await self.habitRepository.fetchHabitStats(userId: userId).habitsDoneToday
    }
}



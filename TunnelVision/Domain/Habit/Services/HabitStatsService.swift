import Foundation

public final class HabitStatsService: HabitStatsServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol

    public init(habitRepository: HabitRepositoryProtocol) {
        self.habitRepository = habitRepository
    }

    public func dayStreak(for userId: UUID, asOf: Date) async throws -> Int {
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

    public func habitsDoneToday(for userId: UUID) async throws -> Int {
        return try await self.habitRepository.fetchHabitStats(userId: userId).habitsDoneToday
    }
}

import Foundation

public final class HabitStatsService: HabitStatsServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol

    public init(habitRepository: HabitRepositoryProtocol) {
        self.habitRepository = habitRepository
    }

    public func dayStreak(for userId: UUID, asOf: Date) async throws -> Int {
        let dayKey = DomainDateUtils.dayKey(for: asOf)
        let completedDaysList = try await self.habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: dayKey).map(\.dayKey)
        let completedDays = Set(completedDaysList)

        // Walk backwards from `asOf` counting consecutive days with completions.
        var streak = 0
        var cursor = DomainDateUtils.midnightUTC(for: asOf)
        let calendar = DomainDateUtils.calendar
        while true {
            let key = DomainDateUtils.dayKey(for: cursor)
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

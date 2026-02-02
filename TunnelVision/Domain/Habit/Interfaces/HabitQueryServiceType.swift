import Foundation

public protocol HabitQueryServiceProtocol: HabitQueryService {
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

public protocol HabitQueryService: AnyObject, Sendable {
    func fetchHabits() async throws -> [Habit]
}

public protocol OccurrenceServiceProtocol: Sendable {
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    @discardableResult
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletion
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func skip(habitId: UUID, date: Date) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
}

public extension OccurrenceServiceProtocol {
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
    func skip(habitId: UUID, date: Date) async throws {
        try await skip(habitId: habitId, date: date)
    }
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double) async throws {
        try await setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: nil)
    }
}

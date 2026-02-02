import Foundation

// MARK: - Repository Protocol

@MainActor
public protocol HabitFeedRepositoryProtocol: Sendable {
    func loadDay(date: Date) async throws -> HabitDayBundle
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletionRecord
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func skip(habitId: UUID, on date: Date) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
    func clearCaches() async
}

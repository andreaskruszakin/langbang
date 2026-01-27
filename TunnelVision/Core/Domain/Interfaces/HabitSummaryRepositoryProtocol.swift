import Foundation

public protocol HabitSummaryRepositoryProtocol: Sendable {
    func fetchHabitSummary(id: UUID) async throws -> HabitSummary
    func fetchHabitSummaries(userId: UUID) async throws -> [HabitSummary]
    func fetchHabitSummaries(ids: [UUID]) async throws -> [HabitSummary]
}

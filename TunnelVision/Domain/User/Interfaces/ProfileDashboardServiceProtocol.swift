import Foundation

public protocol ProfileDashboardServiceProtocol: Sendable {
    func fetchVisionSummaries(userId: UUID, dayKey: String) async throws -> [VisionSummary]
    func fetchSetupGroups(userId: UUID) async throws -> [ProfileSetupGroup]
    func fetchPublicSetupGroups(userId: UUID, viewerId: UUID?) async throws -> [ProfileSetupGroup]
    func fetchHabitCompletionCount(userId: UUID) async throws -> Int
    func fetchPublicHabitCompletionCount(userId: UUID) async throws -> Int
    func fetchPercentileRank(userId: UUID) async throws -> Int?
    func fetchHabit(id: UUID) async throws -> Habit
}

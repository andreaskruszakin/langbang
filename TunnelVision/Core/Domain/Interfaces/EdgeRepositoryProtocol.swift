import Foundation

public protocol EdgeRepositoryProtocol: Sendable {

    func callStartCAS(habitId: UUID, dayKey: String, startAt: String, ifMatch: Date) async throws -> String

    func callProgressCAS(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, ifMatch: Date) async throws -> String

    func callUncompleteCAS(habitId: UUID, dayKey: String, ifMatch: Date) async throws -> String

    func fetchPercentileRank(userId: UUID) async throws -> Int?
}

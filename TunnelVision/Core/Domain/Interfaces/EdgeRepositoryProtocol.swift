import Foundation

public protocol EdgeRepositoryProtocol: Sendable {
    func fetchPercentileRank(userId: UUID) async throws -> Int?
}

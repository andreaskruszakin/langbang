import Foundation

/// Protocol to allow swapping mock/real implementations
@MainActor
public protocol LeaderboardServiceProtocol: Sendable {
    func fetchLeaderboard(for userId: UUID, metric: LeaderboardMetric) async throws -> [LeaderboardEntry]
}

public enum LeaderboardServiceError: Error {
    case failed
    case notAuthenticated
}
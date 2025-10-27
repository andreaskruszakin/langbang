import Foundation

// Protocol to allow swapping mock/real implementations
public protocol LeaderboardServiceProtocol {
    func fetchLeaderboard(metric: LeaderboardMetric) async throws -> [LeaderboardEntry]
}

public enum LeaderboardServiceError: Error { case failed }

// Mock implementation with static sample data
public final class MockLeaderboardService: LeaderboardServiceProtocol {
    private let sample: [LeaderboardEntry]

    public init() {
        self.sample = [
            .init(username: "me", avatarURL: URL(string: "https://picsum.photos/seed/me/200"), streaks: 33, habitsDone: 120, proofsTaken: 58),
            .init(username: "marcomargittai", avatarURL: URL(string: "https://picsum.photos/seed/a/200"), streaks: 32, habitsDone: 140, proofsTaken: 44),
            .init(username: "mikekacson", avatarURL: URL(string: "https://picsum.photos/seed/b/200"), streaks: 24, habitsDone: 90, proofsTaken: 61),
            .init(username: "imanali", avatarURL: URL(string: "https://picsum.photos/seed/c/200"), streaks: 21, habitsDone: 60, proofsTaken: 25)
        ]
    }

    public func fetchLeaderboard(metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        // Simulate slight latency and return sorted results
        try await Task.sleep(nanoseconds: 150_000_000)
        let sorted = sort(entries: sample, by: metric)
        return assignRanks(sorted)
    }

    private func sort(entries: [LeaderboardEntry], by metric: LeaderboardMetric) -> [LeaderboardEntry] {
        switch metric {
        case .streaks: return entries.sorted { $0.streaks > $1.streaks }
        case .habitsDone: return entries.sorted { $0.habitsDone > $1.habitsDone }
        case .proofsTaken: return entries.sorted { $0.proofsTaken > $1.proofsTaken }
        }
    }

    private func assignRanks(_ entries: [LeaderboardEntry]) -> [LeaderboardEntry] {
        var ranked: [LeaderboardEntry] = []
        ranked.reserveCapacity(entries.count)
        var rank = 1
        for e in entries {
            var copy = e
            copy.rank = rank
            ranked.append(copy)
            rank += 1
        }
        return ranked
    }
}




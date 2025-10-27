import Foundation

// Lightweight models for the Leaderboard feature

public enum LeaderboardMetric: CaseIterable, Equatable {
    case streaks
    case habitsDone
    case proofsTaken

    public var title: String {
        switch self {
        case .streaks: return "Streaks"
        case .habitsDone: return "Habits Done"
        case .proofsTaken: return "Proofs Taken"
        }
    }
}

public struct LeaderboardEntry: Identifiable, Equatable {
    public let id: UUID
    public let username: String
    public let avatarURL: URL?

    // Metrics
    public let streaks: Int
    public let habitsDone: Int
    public let proofsTaken: Int

    // Derived ranking (computed in VM)
    public var rank: Int = 0

    public init(id: UUID = UUID(), username: String, avatarURL: URL?, streaks: Int, habitsDone: Int, proofsTaken: Int, rank: Int = 0) {
        self.id = id
        self.username = username
        self.avatarURL = avatarURL
        self.streaks = streaks
        self.habitsDone = habitsDone
        self.proofsTaken = proofsTaken
        self.rank = rank
    }
}




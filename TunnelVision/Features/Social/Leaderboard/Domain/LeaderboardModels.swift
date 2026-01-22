import Foundation

// Lightweight models for the Leaderboard feature

public enum LeaderboardMetric: CaseIterable, Equatable, Codable, Sendable {
    case streaks
    case habitsDone

    public var title: String {
        switch self {
        case .streaks: return "Streaks"
        case .habitsDone: return "Habits Done"
        }
    }
}

public struct LeaderboardEntry: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let username: String
    public let avatarURL: URL?
    public let isPremium: Bool

    // Metrics
    public let streaks: Int
    public let habitsDone: Int

    // Derived ranking (computed in VM)
    public var rank: Int = 0

    public init(id: UUID = UUID(), username: String, avatarURL: URL?, streaks: Int, habitsDone: Int, rank: Int = 0, isPremium: Bool = false) {
        self.id = id
        self.username = username
        self.avatarURL = avatarURL
        self.streaks = streaks
        self.habitsDone = habitsDone
        self.rank = rank
        self.isPremium = isPremium
    }
}



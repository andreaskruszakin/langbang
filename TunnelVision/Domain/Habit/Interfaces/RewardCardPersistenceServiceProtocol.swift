import Foundation

public struct RewardCardCurrentUserSnapshot: Equatable, Sendable {
    public let userId: UUID
    public let state: RewardCardState?
    public let unlockedQuotes: [UnlockedRewardQuote]

    public init(
        userId: UUID,
        state: RewardCardState?,
        unlockedQuotes: [UnlockedRewardQuote]
    ) {
        self.userId = userId
        self.state = state
        self.unlockedQuotes = unlockedQuotes
    }
}

public enum RewardCardCurrentUserLoadResult: Equatable, Sendable {
    case noCurrentUser
    case loaded(RewardCardCurrentUserSnapshot)

    public var snapshot: RewardCardCurrentUserSnapshot? {
        if case let .loaded(snapshot) = self {
            return snapshot
        }
        return nil
    }
}

public protocol RewardCardPersistenceServiceProtocol: Sendable {
    func cachedCurrentUserRewardCardSnapshot() -> RewardCardCurrentUserLoadResult
    func loadCurrentUserRewardCardSnapshot() async -> RewardCardCurrentUserLoadResult
    func cacheCurrentUserRewardCardState(_ state: RewardCardState)
    func persistCurrentUserRewardCardState(_ state: RewardCardState) async
    func cacheCurrentUserUnlockedQuote(_ quote: RewardQuote, unlockedAt: Date)
    func persistCurrentUserUnlockedQuote(_ quote: RewardQuote, unlockedAt: Date) async
}

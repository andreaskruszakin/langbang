import Foundation

public protocol RewardCardRepositoryProtocol: Sendable {
    func cacheState(_ state: RewardCardState, for userId: UUID)
    func cachedState(userId: UUID) -> RewardCardState?
    func cachedUnlockedQuotes(userId: UUID) -> [UnlockedRewardQuote]
    func fetchState(userId: UUID) async throws -> RewardCardState?
    func saveState(_ state: RewardCardState, for userId: UUID) async throws
    func cacheUnlockedQuote(_ quote: RewardQuote, unlockedAt: Date, for userId: UUID)
    func fetchUnlockedQuotes(userId: UUID) async throws -> [UnlockedRewardQuote]
    func unlockQuote(_ quote: RewardQuote, unlockedAt: Date, for userId: UUID) async throws
}

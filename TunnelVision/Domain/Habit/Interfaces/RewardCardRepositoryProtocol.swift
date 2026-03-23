import Foundation

public protocol RewardCardRepositoryProtocol: Sendable {
    func fetchState(userId: UUID) async throws -> RewardCardState?
    func saveState(_ state: RewardCardState, for userId: UUID) async throws
    func fetchUnlockedQuotes(userId: UUID) async throws -> [UnlockedRewardQuote]
    func unlockQuote(_ quote: RewardQuote, unlockedAt: Date, for userId: UUID) async throws
}

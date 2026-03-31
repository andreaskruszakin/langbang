import Foundation

final class RewardCardPersistenceService: RewardCardPersistenceServiceProtocol, @unchecked Sendable {
    private let repository: RewardCardRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let activeUserLock = NSLock()
    private var activeUserId: UUID?

    init(
        repository: RewardCardRepositoryProtocol,
        sessionProvider: AuthSessionProviding
    ) {
        self.repository = repository
        self.sessionProvider = sessionProvider
    }

    func cachedCurrentUserRewardCardSnapshot() -> RewardCardCurrentUserLoadResult {
        guard let userId = resolveCurrentUserId(allowBootstrap: true) else {
            return .noCurrentUser
        }

        let snapshot = RewardCardCurrentUserSnapshot(
            userId: userId,
            state: repository.cachedState(userId: userId),
            unlockedQuotes: repository.cachedUnlockedQuotes(userId: userId)
        )
        return .loaded(snapshot)
    }

    func loadCurrentUserRewardCardSnapshot() async -> RewardCardCurrentUserLoadResult {
        guard let userId = resolveCurrentUserId(allowBootstrap: true) else {
            return .noCurrentUser
        }

        async let stateTask = repository.fetchState(userId: userId)
        async let unlocksTask = repository.fetchUnlockedQuotes(userId: userId)
        let snapshot = RewardCardCurrentUserSnapshot(
            userId: userId,
            state: (try? await stateTask) ?? repository.cachedState(userId: userId),
            unlockedQuotes: (try? await unlocksTask) ?? repository.cachedUnlockedQuotes(userId: userId)
        )
        return .loaded(snapshot)
    }

    func cacheCurrentUserRewardCardState(_ state: RewardCardState) {
        guard let userId = resolveCurrentUserId(allowBootstrap: true) else { return }
        repository.cacheState(state, for: userId)
    }

    func persistCurrentUserRewardCardState(_ state: RewardCardState) async {
        guard let userId = resolveCurrentUserId(allowBootstrap: true) else { return }
        do {
            try await repository.saveState(state, for: userId)
        } catch {
            #if DEBUG
            print("⚠️ [RewardCardPersistenceService] Failed to persist state: \(error)")
            #endif
        }
    }

    func cacheCurrentUserUnlockedQuote(_ quote: RewardQuote, unlockedAt: Date) {
        guard let userId = resolveCurrentUserId(allowBootstrap: true) else { return }
        repository.cacheUnlockedQuote(quote, unlockedAt: unlockedAt, for: userId)
    }

    func persistCurrentUserUnlockedQuote(_ quote: RewardQuote, unlockedAt: Date) async {
        guard let userId = resolveCurrentUserId(allowBootstrap: true) else { return }
        do {
            try await repository.unlockQuote(quote, unlockedAt: unlockedAt, for: userId)
        } catch {
            #if DEBUG
            print("⚠️ [RewardCardPersistenceService] Failed to persist unlock: \(error)")
            #endif
        }
    }

    private func resolveCurrentUserId(allowBootstrap: Bool) -> UUID? {
        let sessionUserId = sessionProvider.getCurrentSession()?.userId

        activeUserLock.lock()
        defer { activeUserLock.unlock() }

        guard let sessionUserId else {
            activeUserId = nil
            return nil
        }

        if let activeUserId {
            guard activeUserId == sessionUserId else {
                self.activeUserId = nil
                return nil
            }
            return activeUserId
        }

        guard allowBootstrap else { return nil }
        activeUserId = sessionUserId
        return sessionUserId
    }
}

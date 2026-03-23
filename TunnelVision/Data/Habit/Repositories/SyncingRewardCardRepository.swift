import Foundation

final class SyncingRewardCardRepository: RewardCardRepositoryProtocol, @unchecked Sendable {
    private let local: LocalRewardCardRepository
    private let remote: RemoteRewardCardRepository
    private let stateCacheLock = NSLock()
    private var stateCache: [UUID: RewardCardState] = [:]

    init(local: LocalRewardCardRepository, remote: RemoteRewardCardRepository) {
        self.local = local
        self.remote = remote
    }

    func cacheState(_ state: RewardCardState, for userId: UUID) {
        cacheResolvedState(state, for: userId)
        local.saveState(state, userId: userId)
    }

    func cachedState(userId: UUID) -> RewardCardState? {
        resolvePreferredState(
            local: cachedState(for: userId),
            remote: local.fetchState(userId: userId)
        )
    }

    func fetchState(userId: UUID) async throws -> RewardCardState? {
        let cachedState = cachedState(for: userId)
        let localState = resolvePreferredState(
            local: cachedState,
            remote: local.fetchState(userId: userId)
        )

        do {
            let remoteState = try await remote.fetchState(userId: userId)
            let resolvedState = resolvePreferredState(local: localState, remote: remoteState)

            guard let resolvedState else { return nil }

            cacheResolvedState(resolvedState, for: userId)

            if localState != resolvedState {
                local.saveState(resolvedState, userId: userId)
            }

            if remoteState != resolvedState {
                try? await remote.saveState(resolvedState, userId: userId)
            }

            return resolvedState
        } catch {
            return localState
        }
    }

    func saveState(_ state: RewardCardState, for userId: UUID) async throws {
        cacheResolvedState(state, for: userId)
        local.saveState(state, userId: userId)

        do {
            try await remote.saveState(state, userId: userId)
        } catch {
            #if DEBUG
            print("⚠️ [SyncingRewardCardRepository] Failed to sync reward state: \(error)")
            #endif
        }
    }

    func fetchUnlockedQuotes(userId: UUID) async throws -> [UnlockedRewardQuote] {
        let localQuotes = local.fetchUnlockedQuotes(userId: userId)

        do {
            let remoteQuotes = try await remote.fetchUnlockedQuotes(userId: userId)
            if !remoteQuotes.isEmpty {
                local.saveUnlockedQuotes(remoteQuotes, userId: userId)
                return remoteQuotes
            }

            if !localQuotes.isEmpty {
                for item in localQuotes {
                    try? await remote.unlockQuote(
                        item.quote,
                        unlockedAt: item.unlockedAt ?? Date(),
                        userId: userId
                    )
                }
                return localQuotes
            }

            return []
        } catch {
            return localQuotes
        }
    }

    func cacheUnlockedQuote(_ quote: RewardQuote, unlockedAt: Date, for userId: UUID) {
        var existing = local.fetchUnlockedQuotes(userId: userId)
        if existing.contains(where: { $0.id == quote.id }) == false {
            existing.insert(UnlockedRewardQuote(quote: quote, unlockedAt: unlockedAt), at: 0)
            local.saveUnlockedQuotes(existing, userId: userId)
        }
    }

    func unlockQuote(_ quote: RewardQuote, unlockedAt: Date, for userId: UUID) async throws {
        cacheUnlockedQuote(quote, unlockedAt: unlockedAt, for: userId)

        do {
            try await remote.unlockQuote(quote, unlockedAt: unlockedAt, userId: userId)
        } catch {
            #if DEBUG
            print("⚠️ [SyncingRewardCardRepository] Failed to sync unlocked reward quote: \(error)")
            #endif
        }
    }

    private func resolvePreferredState(
        local: RewardCardState?,
        remote: RewardCardState?
    ) -> RewardCardState? {
        switch (local, remote) {
        case let (local?, remote?):
            return local.updatedAt >= remote.updatedAt ? local : remote
        case let (local?, nil):
            return local
        case let (nil, remote?):
            return remote
        case (nil, nil):
            return nil
        }
    }

    private func cachedState(for userId: UUID) -> RewardCardState? {
        stateCacheLock.withLock {
            stateCache[userId]
        }
    }

    private func cacheResolvedState(_ state: RewardCardState, for userId: UUID) {
        stateCacheLock.withLock {
            stateCache[userId] = state
        }
    }
}

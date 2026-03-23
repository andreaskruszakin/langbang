import Foundation

final class SyncingRewardCardRepository: RewardCardRepositoryProtocol {
    private let local: LocalRewardCardRepository
    private let remote: RemoteRewardCardRepository

    init(local: LocalRewardCardRepository, remote: RemoteRewardCardRepository) {
        self.local = local
        self.remote = remote
    }

    func fetchState(userId: UUID) async throws -> RewardCardState? {
        let localState = local.fetchState(userId: userId)

        do {
            if let remoteState = try await remote.fetchState(userId: userId) {
                local.saveState(remoteState, userId: userId)
                return remoteState
            }

            if let localState {
                try? await remote.saveState(localState, userId: userId)
                return localState
            }

            return nil
        } catch {
            return localState
        }
    }

    func saveState(_ state: RewardCardState, for userId: UUID) async throws {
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

    func unlockQuote(_ quote: RewardQuote, unlockedAt: Date, for userId: UUID) async throws {
        var existing = local.fetchUnlockedQuotes(userId: userId)
        if existing.contains(where: { $0.id == quote.id }) == false {
            existing.insert(UnlockedRewardQuote(quote: quote, unlockedAt: unlockedAt), at: 0)
            local.saveUnlockedQuotes(existing, userId: userId)
        }

        do {
            try await remote.unlockQuote(quote, unlockedAt: unlockedAt, userId: userId)
        } catch {
            #if DEBUG
            print("⚠️ [SyncingRewardCardRepository] Failed to sync unlocked reward quote: \(error)")
            #endif
        }
    }
}

import Foundation

/// Internal Local Data Source for Leaderboard.
/// Uses the encapsulated CacheStore (JSON) for ephemeral social data.
final class LocalLeaderboardRepository {
    private let store: CacheStore<[LeaderboardEntry]>
    private let policy = CachePolicy(ttl: 60 * 5, staleWhileRevalidate: 60 * 60 * 12)
    
    init(registry: CacheRegistry, namespace: String = "leaderboard-cache") {
        self.store = CacheStore<[LeaderboardEntry]>(namespace: namespace, registry: registry)
    }
    
    func fetchCached(userId: UUID, metric: LeaderboardMetric) async -> CacheResult<[LeaderboardEntry]> {
        let key = cacheKey(for: userId, metric: metric)
        return await store.get(key, policy: policy)
    }
    
    func save(_ entries: [LeaderboardEntry], userId: UUID, metric: LeaderboardMetric) async {
        let key = cacheKey(for: userId, metric: metric)
        await store.set(entries, for: key)
    }
    
    private func cacheKey(for userId: UUID, metric: LeaderboardMetric) -> String {
        let userPrefix = userId.uuidString.lowercased()
        switch metric {
        case .streaks: return "leaderboard_\(userPrefix)_streaks"
        case .habitsDone: return "leaderboard_\(userPrefix)_habits_done"
        }
    }
}

/// The 'Brain' that coordinates Remote and Local Leaderboard data.
final class SyncingLeaderboardRepository: LeaderboardServiceProtocol {
    private let remote: LeaderboardServiceProtocol
    private let local: LocalLeaderboardRepository
    
    init(
        remote: LeaderboardServiceProtocol,
        cacheRegistry: CacheRegistry,
        cacheNamespace: String = "leaderboard-cache"
    ) {
        self.remote = remote
        self.local = LocalLeaderboardRepository(registry: cacheRegistry, namespace: cacheNamespace)
    }
    
    func fetchLeaderboard(for userId: UUID, metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        do {
            let fresh = try await remote.fetchLeaderboard(for: userId, metric: metric)
            await local.save(fresh, userId: userId, metric: metric)
            return fresh
        } catch {
            let cachedResult = await local.fetchCached(userId: userId, metric: metric)
            switch cachedResult {
            case .hit(let entries), .stale(let entries):
                return entries
            case .miss:
                throw error
            }
        }
    }
}

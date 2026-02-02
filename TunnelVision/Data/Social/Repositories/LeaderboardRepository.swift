import Foundation

/// Internal Local Data Source for Leaderboard.
/// Uses the encapsulated CacheStore (JSON) for ephemeral social data.
final class LocalLeaderboardRepository {
    private let store: CacheStore<[LeaderboardEntry]>
    private let policy = CachePolicy(ttl: 60 * 5, staleWhileRevalidate: 60 * 60 * 12)
    
    init(registry: CacheRegistry) {
        self.store = CacheStore<[LeaderboardEntry]>(namespace: "leaderboard-cache", registry: registry)
    }
    
    func fetchCached(metric: LeaderboardMetric) async -> CacheResult<[LeaderboardEntry]> {
        let key = cacheKey(for: metric)
        return await store.get(key, policy: policy)
    }
    
    func save(_ entries: [LeaderboardEntry], metric: LeaderboardMetric) async {
        let key = cacheKey(for: metric)
        await store.set(entries, for: key)
    }
    
    private func cacheKey(for metric: LeaderboardMetric) -> String {
        switch metric {
        case .streaks: return "leaderboard_streaks"
        case .habitsDone: return "leaderboard_habits_done"
        }
    }
}

/// The 'Brain' that coordinates Remote and Local Leaderboard data.
final class SyncingLeaderboardRepository: LeaderboardServiceProtocol {
    private let remote: LeaderboardServiceProtocol
    private let local: LocalLeaderboardRepository
    
    init(remote: LeaderboardServiceProtocol, cacheRegistry: CacheRegistry) {
        self.remote = remote
        self.local = LocalLeaderboardRepository(registry: cacheRegistry)
    }
    
    func fetchLeaderboard(for userId: UUID, metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        // Implement Offline-First for Leaderboard
        let cachedResult = await local.fetchCached(metric: metric)
        
        switch cachedResult {
        case .hit(let entries):
            return entries
        case .stale(let entries):
            // Return stale, but refresh in background
            Task {
                if let fresh = try? await remote.fetchLeaderboard(for: userId, metric: metric) {
                    await local.save(fresh, metric: metric)
                }
            }
            return entries
        case .miss:
            let fresh = try await remote.fetchLeaderboard(for: userId, metric: metric)
            await local.save(fresh, metric: metric)
            return fresh
        }
    }
}

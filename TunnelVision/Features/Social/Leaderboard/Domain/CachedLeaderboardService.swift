import Foundation

@MainActor
final class CachedLeaderboardService: LeaderboardServiceProtocol {
    private let base: LeaderboardServiceProtocol
    private let sessionProvider: AuthSessionProviding
    private let cacheStore: CacheStore<[LeaderboardEntry]>
    private let policy: CachePolicy

    init(
        base: LeaderboardServiceProtocol,
        sessionProvider: AuthSessionProviding,
        policy: CachePolicy = CachePolicy(ttl: 120)
    ) {
        self.base = base
        self.sessionProvider = sessionProvider
        self.cacheStore = CacheStore(namespace: "leaderboard-cache")
        self.policy = policy
    }

    func fetchLeaderboard(metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        let key = cacheKey(metric: metric)
        switch cacheStore.get(key, policy: policy) {
        case .hit(let cached):
            return cached
        case .stale:
            break
        case .miss:
            break
        }

        let fresh = try await base.fetchLeaderboard(metric: metric)
        cacheStore.set(fresh, for: key)
        return fresh
    }

    private func cacheKey(metric: LeaderboardMetric) -> String {
        let userId = sessionProvider.getCurrentSession()?.userId.uuidString ?? "anonymous"
        return "\(userId.lowercased())-\(metric.title.lowercased().replacingOccurrences(of: " ", with: "-"))"
    }
}

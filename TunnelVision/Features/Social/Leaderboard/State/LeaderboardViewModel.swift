import Foundation
import Observation

// ViewModel for LeaderboardView
@MainActor
@Observable
final class LeaderboardViewModel {
    var entries: [LeaderboardEntry] = []
    var metric: LeaderboardMetric = .streaks
    var isLoading: Bool = false
    var errorMessage: String?
    var isStale: Bool = false

    private let service: LeaderboardServiceProtocol
    private let cacheStore = CacheStore<[LeaderboardEntry]>(namespace: "leaderboard-cache")
    private let cachePolicy = CachePolicy(ttl: 60 * 5, staleWhileRevalidate: 60 * 60 * 12)

    init(service: LeaderboardServiceProtocol? = nil) {
        self.service = service ?? MockLeaderboardService()
    }

    @MainActor
    func load() async {
        let cacheKey = cacheKey(for: metric)
        switch cacheStore.get(cacheKey, policy: cachePolicy) {
        case .hit(let cached):
            entries = cached
            isStale = false
        case .stale(let cached):
            entries = cached
            isStale = true
        case .miss:
            break
        }

        isLoading = entries.isEmpty
        errorMessage = nil
        do {
            let result = try await service.fetchLeaderboard(metric: metric)
            #if DEBUG
            print("🏆 [LeaderboardVM] Received \(result.count) entries from service")
            #endif
            entries = result
            isStale = false
            cacheStore.set(result, for: cacheKey)
            isLoading = false
        } catch {
            #if DEBUG
            print("🏆 [LeaderboardVM] ERROR: \(error)")
            #endif
            if entries.isEmpty {
                errorMessage = "Failed to load leaderboard"
            } else {
                isStale = true
            }
            isLoading = false
        }
    }

    private func cacheKey(for metric: LeaderboardMetric) -> String {
        switch metric {
        case .streaks:
            return "leaderboard_streaks"
        case .habitsDone:
            return "leaderboard_habits_done"
        }
    }
}

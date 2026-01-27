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

    private let service: LeaderboardServiceProtocol

    init(service: LeaderboardServiceProtocol? = nil) {
        self.service = service ?? MockLeaderboardService()
    }

    @MainActor
    func load() async {
        isLoading = true
        errorMessage = nil
        do {
            let result = try await service.fetchLeaderboard(metric: metric)
            #if DEBUG
            print("🏆 [LeaderboardVM] Received \(result.count) entries from service")
            #endif
            entries = result
            isLoading = false
        } catch {
            #if DEBUG
            print("🏆 [LeaderboardVM] ERROR: \(error)")
            #endif
            errorMessage = "Failed to load leaderboard"
            isLoading = false
        }
    }
}

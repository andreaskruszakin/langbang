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

    init(service: LeaderboardServiceProtocol? = nil) {
        self.service = service ?? MockLeaderboardService()
    }

    @MainActor
    func load() async {
        isLoading = entries.isEmpty
        errorMessage = nil
        
        do {
            let result = try await service.fetchLeaderboard(metric: metric)
            #if DEBUG
            print("🏆 [LeaderboardVM] Received \(result.count) entries")
            #endif
            entries = result
            isStale = false
            isLoading = false
        } catch {
            #if DEBUG
            print("🏆 [LeaderboardVM] ERROR: \(error)")
            #endif
            if entries.isEmpty {
                errorMessage = "Failed to load leaderboard"
            }
            isLoading = false
        }
    }
}

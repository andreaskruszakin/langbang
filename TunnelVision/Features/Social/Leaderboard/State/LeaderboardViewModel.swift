import Foundation

// ViewModel for LeaderboardView
@MainActor
final class LeaderboardViewModel: ObservableObject {
    @Published var entries: [LeaderboardEntry] = []
    @Published var metric: LeaderboardMetric = .streaks {
        didSet { Task { await load() } }
    }
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    private let service: LeaderboardServiceProtocol

    init(service: LeaderboardServiceProtocol = MockLeaderboardService()) {
        self.service = service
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


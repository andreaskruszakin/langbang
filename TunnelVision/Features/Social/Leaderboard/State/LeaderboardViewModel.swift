import Foundation

// ViewModel for LeaderboardView
final class LeaderboardViewModel: ObservableObject {
    @Published var entries: [LeaderboardEntry] = []
    @Published var metric: LeaderboardMetric = .streaks {
        didSet { Task { await load() } }
    }
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    private let service: LeaderboardServiceProtocol
    private var cache: [LeaderboardMetric: (date: Date, data: [LeaderboardEntry])] = [:]
    private let cacheTTL: TimeInterval = 120 // seconds

    init(service: LeaderboardServiceProtocol = MockLeaderboardService()) {
        self.service = service
    }

    @MainActor
    func load() async {
        // 1) Serve instantly from disk cache if present (even if old)
        if let disk = LeaderboardCache.shared.load(metric: metric) {
            entries = disk.entries
        } else if let cached = cache[metric], Date().timeIntervalSince(cached.date) < cacheTTL {
            // 2) Else serve from memory cache when fresh
            entries = cached.data
            return
        }
        isLoading = true
        errorMessage = nil
        do {
            let result = try await service.fetchLeaderboard(metric: metric)
            #if DEBUG
            print("🏆 [LeaderboardVM] Received \(result.count) entries from service")
            #endif
            entries = result
            cache[metric] = (date: Date(), data: result)
            LeaderboardCache.shared.save(result, metric: metric)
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




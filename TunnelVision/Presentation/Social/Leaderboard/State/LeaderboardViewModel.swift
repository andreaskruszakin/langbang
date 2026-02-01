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
    private let authStore: AuthStoreProtocol
    private let avatarStore: AvatarStoreProtocol

    init(
        service: LeaderboardServiceProtocol,
        authStore: AuthStoreProtocol,
        avatarStore: AvatarStoreProtocol
    ) {
        self.service = service
        self.authStore = authStore
        self.avatarStore = avatarStore
    }

    @MainActor
    func load() async {
        guard let userId = authStore.session?.userId else {
            errorMessage = "Not authenticated"
            return
        }
        
        isLoading = entries.isEmpty
        errorMessage = nil
        
        do {
            let result = try await service.fetchLeaderboard(for: userId, metric: metric)
            #if DEBUG
            print("🏆 [LeaderboardVM] Received \(result.count) entries")
            #endif
            
            // Side effect: update avatar store
            result.forEach { entry in
                avatarStore.upsert(
                    userId: entry.id.uuidString,
                    url: entry.avatarURL?.absoluteString,
                    username: entry.username,
                    displayName: entry.username
                )
            }
            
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
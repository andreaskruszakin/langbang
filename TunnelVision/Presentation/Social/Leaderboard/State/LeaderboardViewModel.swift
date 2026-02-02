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
    
    struct AvatarInfo: Identifiable, Equatable {
        let id: String
        let url: String?
        
        var userId: String { id }
    }
    
    var currentUserAvatar: AvatarInfo? {
        guard let currentUserId = authStore.session?.userId else { return nil }
        
        // Try to find current user in entries
        if let entry = entries.first(where: { $0.id == currentUserId }) {
            return AvatarInfo(
                id: entry.id.uuidString,
                url: entry.avatarURL?.absoluteString
            )
        }
        
        // Fallback to profile data if not in entries
        if let profile = authStore.userProfile {
            return AvatarInfo(
                id: currentUserId.uuidString,
                url: profile.profileImageUrl
            )
        }
        
        return nil
    }
    
    func isCurrentUser(_ entry: LeaderboardEntry) -> Bool {
        if let me = authStore.userProfile?.username {
            return entry.username.lowercased() == me.lowercased()
        }
        return false
    }
    
    var orbitingAvatars: [AvatarInfo] {
        let currentUserId = authStore.session?.userId
        return entries
            .filter { $0.id != currentUserId }
            .prefix(5)
            .map { entry in
                AvatarInfo(
                    id: entry.id.uuidString,
                    url: entry.avatarURL?.absoluteString
                )
            }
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
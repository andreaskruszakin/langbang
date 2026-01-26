import Foundation
import SwiftUI
import Combine

@MainActor
final class ProfileViewModel: ObservableObject {
    typealias VisionSummary = ProfileVisionSummary
    typealias SetupItem = ProfileSetupItem
    typealias SetupGroup = ProfileSetupGroup

    @Published var displayName: String = ""
    @Published var username: String = ""
    @Published var avatarURL: String?
    @Published var userId: String = ""
    @Published var streakDays: Int = 0
    @Published var habitsDone: Int = 0
    @Published var visions: [VisionSummary] = []
    @Published var setupGroups: [SetupGroup] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var isNameLoaded: Bool = false
    /// Bucketed percentile rank (1, 5, 10, 25, 50) or nil if bottom 50%
    @Published var percentileRank: Int?
    /// User's account creation date (for "member since" display)
    @Published var memberSinceDate: Date = Date()

    private let authStore: AuthStore
    private let profileService: ProfileService
    private let dashboardService: ProfileDashboardService
    private let loginStreakService: AuthLoginStreakService
    private var cancellables: Set<AnyCancellable> = []

    init(
        dependencies: AppDependencies,
        dashboardService: ProfileDashboardService? = nil
    ) {
        let deps = dependencies
        self.authStore = deps.authStore
        self.profileService = deps.profileService
        self.dashboardService = dashboardService ?? deps.profileDashboardService
        self.loginStreakService = deps.loginStreakService
        bindProfileUpdates()
    }

    func onAppear() {
        Task { await loadAll() }
    }

    func refresh() { Task { await loadAll(force: true) } }

    private func loadAll(force: Bool = false) async {
        isLoading = true
        defer { isLoading = false }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadProfile() }
            group.addTask { await self.loadVisionsProgress() }
            group.addTask { await self.loadMetrics() }
            group.addTask { await self.loadSetupGroups() }
            group.addTask { await self.loadPercentileRank() }
        }
    }

    private func loadProfile() async {
        if let p = authStore.userProfile {
            await MainActor.run { apply(profile: p) }
        }
        guard let uid = authStore.currentUser?.id else { return }
        do {
            let p = try await profileService.fetchProfile(id: uid)
            await MainActor.run {
                if let p { apply(profile: p) }
            }
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    private func loadVisionsProgress() async {
        guard let uid = authStore.currentUser?.id else {
            self.visions = []
            return
        }
        do {
            let todayKey = Date().tv_dayKey()
            let summaries = try await dashboardService.fetchVisionSummaries(userId: uid, dayKey: todayKey)
            self.visions = summaries
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadVisionsProgress failed: \(error.localizedDescription)")
#endif
            self.visions = []
        }
    }

    // Note: normalizedTitle() moved to String?.orDefault() extension in Core/Utils/String+Extensions.swift

    private func loadMetrics() async {
        // 1) Show cached streak immediately for instant UI
        if let profile = authStore.userProfile, let loginStreak = profile.stats.loginStreak {
            self.streakDays = loginStreak
        }
        
        guard let uid = authStore.currentUser?.id else {
            self.streakDays = 0
            self.habitsDone = 0
            return
        }

        do {
            // 2) Fetch habits done count
            self.habitsDone = try await dashboardService.fetchHabitCompletionCount(userId: uid)
            
            // 3) Recalculate streak in background (non-blocking)
            let currentStreak = self.streakDays
            Task { @MainActor [weak self] in
                do {
                    guard let self else { return }
                    let correctedStreak = try await self.loginStreakService.recalculateStreak()
                    if currentStreak != correctedStreak {
                        self.streakDays = correctedStreak
                        #if DEBUG
                        print("🔄 [ProfileVM] Streak updated: \(correctedStreak)")
                        #endif
                    }
                } catch {
                    #if DEBUG
                    print("⚠️ [ProfileVM] Background streak recalculation failed: \(error)")
                    #endif
                }
            }
        } catch {
            #if DEBUG
            print("⚠️ [ProfileViewModel] loadMetrics failed: \(error.localizedDescription)")
            #endif
            self.habitsDone = 0
        }
    }

    private func bindProfileUpdates() {
        authStore.$state
            .map(\.userProfile)
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] profile in
                self?.apply(profile: profile)
            }
            .store(in: &cancellables)
    }

    @MainActor
    private func apply(profile: UserProfile) {
        self.userId = profile.id
        let trimmedUsername = profile.username.trimmed
        let trimmedDisplayName = profile.displayName.trimmed
        self.username = trimmedUsername
        self.displayName = trimmedDisplayName
        self.avatarURL = profile.profileImageUrl
        self.memberSinceDate = profile.createdAt
        // Use login streak (daily app usage streak)
        if let loginStreak = profile.stats.loginStreak {
            self.streakDays = loginStreak
        }
        if let done = profile.stats.habitsDone {
            self.habitsDone = done
        }
        // Apply cached percentile from profile stats (bucketed)
        if let rawRank = profile.stats.percentileRank {
            self.percentileRank = Self.bucketPercentile(rawRank)
        }
        let hasName = !(trimmedUsername.isEmpty && trimmedDisplayName.isEmpty)
        withAnimation(.easeInOut(duration: 0.2)) {
            self.isNameLoaded = hasName
        }
        #if DEBUG
        print("[ProfileViewModel] applied displayName='\(self.displayName)' username='\(self.username)' profileImageUrl=\(profile.profileImageUrl ?? "nil")")
        #endif
    }
    
    // MARK: - Setup Groups
    
    private func loadSetupGroups() async {
        guard let uid = authStore.currentUser?.id else {
            self.setupGroups = []
            return
        }
        
        do {
            self.setupGroups = try await dashboardService.fetchSetupGroups(userId: uid)
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadSetupGroups failed: \(error.localizedDescription)")
#endif
            self.setupGroups = []
        }
    }

    // MARK: - Percentile Rank
    
    private func loadPercentileRank() async {
        guard let uid = authStore.currentUser?.id else {
            self.percentileRank = nil
            return
        }
        
        do {
            if let rawRank = try await self.dashboardService.fetchPercentileRank(userId: uid) {
                self.percentileRank = Self.bucketPercentile(rawRank)
            } else {
                self.percentileRank = nil
            }
        } catch {
            #if DEBUG
            print("⚠️ [ProfileViewModel] loadPercentileRank failed: \(error.localizedDescription)")
            #endif
            // Fallback to cached value from profile stats if available
            if let rawRank = authStore.userProfile?.stats.percentileRank {
                self.percentileRank = Self.bucketPercentile(rawRank)
            }
        }
    }
    
    /// Buckets raw percentile into display tiers (1, 5, 10, 25, 50)
    /// Returns nil for bottom 50% (51-100)
    static func bucketPercentile(_ raw: Int) -> Int? {
        // Bottom 50% (rank > 50) = nil (show placeholder)
        guard raw <= 50 else { return nil }
        
        // Bucket into meaningful display tiers
        switch raw {
        case 1:
            return 1      // Top 1%
        case 2...5:
            return 5      // Top 5%
        case 6...10:
            return 10     // Top 10%
        case 11...25:
            return 25     // Top 25%
        case 26...50:
            return 50     // Top 50%
        default:
            return nil
        }
    }
}

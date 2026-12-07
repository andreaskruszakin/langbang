import Foundation
import SwiftUI
import Combine
import Observation

@MainActor
@Observable
final class ProfileViewModel {
    var displayName: String = ""
    var username: String = ""
    var avatarURL: String?
    var userId: String = ""
    var streakDays: Int = 0
    var habitsDone: Int = 0
    var visions: [VisionSummary] = []
    var setupGroups: [ProfileSetupGroup] = []
    var overallInsightsDisplay: HabitInsightsDisplay = .placeholder
    var insightsHeaderDisplay: ProfileInsightsHeaderDisplay = .placeholder
    var isLoading: Bool = false
    var errorMessage: String?
    var isNameLoaded: Bool = false
    var pendingFriendRequestsCount: Int = 0
    var pendingBuddyInvitesCount: Int = 0
    var referralInviteCount: Int = 0
    /// Bucketed percentile rank (1, 5, 10, 25, 50) or nil if bottom 50%
    var percentileRank: Int?
    /// User's account creation date (for "member since" display)
    var memberSinceDate: Date = Date.now

    private let authStore: AuthStoreProtocol
    private let profileService: ProfileServiceProtocol
    private let dashboardService: ProfileDashboardServiceProtocol
    private let loginStreakService: AuthLoginStreakServiceProtocol
    private let insightsService: HabitInsightsServiceProtocol
    private let friendsService: FriendsServiceProtocol
    private let referralService: ReferralServiceProtocol
    private let subscriptionManager: SubscriptionManagerProtocol
    private let habitEventsBus: HabitEventsBusType
    private var cancellables = Set<AnyCancellable>()
    init(
        authStore: AuthStoreProtocol,
        profileService: ProfileServiceProtocol,
        dashboardService: ProfileDashboardServiceProtocol,
        loginStreakService: AuthLoginStreakServiceProtocol,
        insightsService: HabitInsightsServiceProtocol,
        friendsService: FriendsServiceProtocol,
        referralService: ReferralServiceProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        habitEventsBus: HabitEventsBusType
    ) {
        self.authStore = authStore
        self.profileService = profileService
        self.dashboardService = dashboardService
        self.loginStreakService = loginStreakService
        self.insightsService = insightsService
        self.friendsService = friendsService
        self.referralService = referralService
        self.subscriptionManager = subscriptionManager
        self.habitEventsBus = habitEventsBus
        bindProfileUpdates()
        bindHabitEvents()
    }

    /// The running load, so a second request joins it instead of starting ten more calls.
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var lastLoadedAt: Date?
    /// Set when a habit changes while Profile is off screen; the next appearance reloads.
    @ObservationIgnored private var isDirty = true
    @ObservationIgnored private var isVisible = false
    private let freshness: TimeInterval = 30

    /// Every tab switch and closed sheet calls this. It reloads only when a habit changed since
    /// the last load or the data is older than `freshness`; pull to refresh still forces it.
    func onAppear() {
        isVisible = true
        let isStale = lastLoadedAt.map { Date.now.timeIntervalSince($0) > freshness } ?? true
        guard isDirty || isStale else { return }
        startLoad(force: false)
    }

    func onDisappear() {
        isVisible = false
    }

    func refresh() { startLoad(force: true) }

    private func startLoad(force: Bool) {
        if loadTask != nil {
            guard force else { return }
            loadTask?.cancel()
        }
        isDirty = false
        loadTask = Task { [weak self] in
            guard let self else { return }
            await self.loadAll()
            guard !Task.isCancelled else { return }
            self.lastLoadedAt = .now
            self.loadTask = nil
        }
    }

    var pendingSocialRequestsCount: Int {
        pendingFriendRequestsCount + pendingBuddyInvitesCount
    }

    var isPremium: Bool {
        subscriptionManager.isPremium
    }

    private func loadAll() async {
        isLoading = true
        defer { isLoading = false }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadProfile() }
            group.addTask { await self.loadVisionsProgress() }
            group.addTask { await self.loadMetrics() }
            group.addTask { await self.loadSetupGroups() }
            group.addTask { await self.loadPercentileRank() }
            group.addTask { await self.loadOverallInsights() }
            group.addTask { await self.loadPendingFriendRequestsCount() }
            group.addTask { await self.loadPendingBuddyInvitesCount() }
            group.addTask { await self.loadReferralSummary() }
        }
    }

    private func loadProfile() async {
        if let p = authStore.userProfile {
            apply(profile: p)
        }
        guard let uid = authStore.session?.userId else { return }
        do {
            let p = try await profileService.fetchProfile(id: uid)
            if let p { apply(profile: p) }
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    private func loadVisionsProgress() async {
        guard let uid = authStore.session?.userId else {
            self.visions = []
            return
        }
        do {
            let todayKey = Date.now.tv_dayKey()
            let summaries = try await dashboardService.fetchVisionSummaries(userId: uid, dayKey: todayKey)
            self.visions = summaries
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadVisionsProgress failed: \(error.localizedDescription)")
#endif
            // Keep last known data when offline or on transient errors.
        }
    }

    // Note: normalizedTitle() moved to String?.orDefault() extension in Core/Utils/String+Extensions.swift

    private func loadMetrics() async {
        // 1) Show cached streak immediately for instant UI
        if let profile = authStore.userProfile, let loginStreak = profile.stats.loginStreak {
            self.streakDays = loginStreak
        }
        
        guard let uid = authStore.session?.userId else {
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
            if let cached = authStore.userProfile?.stats.habitsDone {
                self.habitsDone = cached
            }
        }
    }

    private func bindProfileUpdates() {
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = authStore.userProfile
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                if let profile = self.authStore.userProfile {
                    self.apply(profile: profile)
                }
                self.bindProfileUpdates()
            }
        }
    }

    private func bindHabitEvents() {
        habitEventsBus.events
            .sink { [weak self] event in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    switch event {
                    case .created,
                         .updated(_),
                         .deleted(_),
                         .autoCompleted,
                         .visionUpdated(_):
                        if self.isVisible {
                            self.refresh()
                        } else {
                            self.isDirty = true
                        }
                    case .started(_),
                         .skipped(_),
                         .undone(_),
                         .progressUpdated(habitId: _, progress: _, completed: _),
                         .breakStateChanged(_):
                        break
                    }
                }
            }
            .store(in: &cancellables)
    }

    @MainActor
    private func apply(profile: AppUser) {
        self.userId = profile.id.uuidString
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
        guard let uid = authStore.session?.userId else {
            self.setupGroups = []
            return
        }
        
        do {
            self.setupGroups = try await dashboardService.fetchSetupGroups(userId: uid)
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadSetupGroups failed: \(error.localizedDescription)")
#endif
            // Keep last known data when offline or on transient errors.
        }
    }

    // MARK: - Overall Insights

    private func loadOverallInsights() async {
        guard let uid = authStore.session?.userId else {
            self.overallInsightsDisplay = .placeholder
            self.insightsHeaderDisplay = .placeholder
            return
        }

        do {
            async let summaryTask = insightsService.loadInsights(userId: uid, asOf: Date.now)
            async let topHabitsTask = insightsService.loadTopHabits(userId: uid, asOf: Date.now, limit: 3)

            let (summary, topHabits) = try await (summaryTask, topHabitsTask)
            let display = HabitInsightsDisplayBuilder.makeDisplay(summary: summary, scope: .overall)
            self.overallInsightsDisplay = display
            self.insightsHeaderDisplay = ProfileInsightsHeaderBuilder.makeDisplay(
                insightsDisplay: display,
                topHabits: topHabits
            )
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadOverallInsights failed: \(error.localizedDescription)")
#endif
            self.overallInsightsDisplay = .placeholder
            self.insightsHeaderDisplay = .placeholder
        }
    }

    private func loadPendingFriendRequestsCount() async {
        guard authStore.session?.userId != nil else {
            pendingFriendRequestsCount = 0
            return
        }
        do {
            let requests = try await friendsService.fetchPendingRequestsWithDetails()
            pendingFriendRequestsCount = requests.count
        } catch {
            // Keep last known count on error
        }
    }

    private func loadPendingBuddyInvitesCount() async {
        guard authStore.session?.userId != nil else {
            pendingBuddyInvitesCount = 0
            return
        }
        do {
            let invites = try await friendsService.fetchPendingBuddyInvites()
            pendingBuddyInvitesCount = invites.count
        } catch {
            // Keep last known count on error
        }
    }

    private func loadReferralSummary() async {
        guard authStore.session?.userId != nil else {
            referralInviteCount = 0
            return
        }
        do {
            let summary = try await referralService.fetchSummary()
            referralInviteCount = summary.count
        } catch {
            // Keep last known count on error
        }
    }

    // MARK: - Percentile Rank
    
    private func loadPercentileRank() async {
        guard let uid = authStore.session?.userId else {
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

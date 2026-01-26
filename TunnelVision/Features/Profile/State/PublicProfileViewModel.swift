import Foundation
import SwiftUI

struct PublicProfilePrefill: Equatable {
    let username: String?
    let displayName: String?
    let avatarURL: String?
}

@MainActor
final class PublicProfileViewModel: ObservableObject {
    typealias SetupItem = ProfileSetupItem
    typealias SetupGroup = ProfileSetupGroup

    private(set) var userId: UUID

    @Published var displayName: String = ""
    @Published var username: String = ""
    @Published var avatarURL: String?
    @Published var streakDays: Int = 0
    @Published var habitsDone: Int = 0
    @Published var setupGroups: [SetupGroup] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var isNameLoaded: Bool = false
    @Published var showHabitsOnPublicProfile: Bool = true
    @Published var isPremium: Bool = false
    @Published var isFriend: Bool = false
    @Published var isBlocked: Bool = false

    private let authStore: AuthStore
    private let profileService: ProfileService
    private let friendsService: FriendsService
    private let analytics: AnalyticsServiceProtocol
    private let avatarStore: AvatarStore
    private let dashboardService: ProfileDashboardService

    init(
        userId: UUID,
        dependencies: AppDependencies,
        analytics: AnalyticsServiceProtocol? = nil,
        dashboardService: ProfileDashboardService? = nil,
        avatarStore: AvatarStore,
        prefill: PublicProfilePrefill? = nil
    ) {
        let deps = dependencies
        self.userId = userId
        self.authStore = deps.authStore
        self.profileService = deps.profileService
        self.friendsService = deps.friendsService
        self.analytics = analytics ?? deps.analyticsService
        self.avatarStore = avatarStore
        self.dashboardService = dashboardService ?? deps.profileDashboardService
        applyPrefill(prefill)
        prefillFromAvatarCache()
    }

    convenience init(
        userId: UUID,
        dependencies: AppDependencies,
        analytics: AnalyticsServiceProtocol? = nil,
        dashboardService: ProfileDashboardService? = nil,
        prefill: PublicProfilePrefill? = nil
    ) {
        self.init(
            userId: userId,
            dependencies: dependencies,
            analytics: analytics,
            dashboardService: dashboardService,
            avatarStore: dependencies.avatarStore,
            prefill: prefill
        )
    }

    func load(userId: UUID? = nil, force: Bool = false) async {
        let resolvedId = userId ?? self.userId
        if resolvedId != self.userId {
            self.userId = resolvedId
        }
        await loadAll(force: force)
    }

    private func loadAll(force: Bool = false) async {
        if isLoading && !force { return }
        isLoading = true
        defer { isLoading = false }
        
        // Run profile and metrics in parallel
        async let profileTask: () = loadProfile()
        async let metricsTask: () = loadMetrics()
        
        // Wait for both tasks
        _ = await (profileTask, metricsTask)
        
        // Only load setup groups after profile loads (needs privacy setting)
        if showHabitsOnPublicProfile {
            await loadSetupGroups()
        } else {
            self.setupGroups = []
        }
    }

    private func prefillFromAvatarCache() {
        let key = userId.supabaseString
        if let record = avatarStore.record(for: key) {
            applyAvatarRecord(record)
        }
    }

    private func applyPrefill(_ prefill: PublicProfilePrefill?) {
        guard let prefill else { return }
        let trimmedDisplay = prefill.displayName?.trimmed ?? ""
        let trimmedUsername = prefill.username?.trimmed ?? ""
        if !trimmedDisplay.isEmpty { self.displayName = trimmedDisplay }
        if !trimmedUsername.isEmpty { self.username = trimmedUsername }
        if let url = prefill.avatarURL, !url.isEmpty { self.avatarURL = url }
        if !(self.displayName.isEmpty && self.username.isEmpty) {
            self.isNameLoaded = true
        }
        avatarStore.upsert(
            userId: userId.supabaseString,
            url: prefill.avatarURL,
            username: prefill.username,
            displayName: prefill.displayName
        )
    }

    private func applyAvatarRecord(_ record: AvatarRecord) {
        let trimmedDisplay = record.displayName?.trimmed ?? ""
        let trimmedUsername = record.username?.trimmed ?? ""

        if !trimmedDisplay.isEmpty { self.displayName = trimmedDisplay }
        if !trimmedUsername.isEmpty { self.username = trimmedUsername }
        if let url = record.profileImageURL, !url.isEmpty { self.avatarURL = url }

        if !(self.displayName.isEmpty && self.username.isEmpty) {
            self.isNameLoaded = true
        }
    }

    private func loadProfile() async {
        #if DEBUG
        print("📌 [PublicProfileViewModel] loading profile for: \(userId.supabaseString)")
        #endif
        do {
            guard let profile = try await profileService.fetchProfile(id: userId) else {
                return
            }
            let username = profile.username.trimmed
            let displayName = profile.displayName.trimmed
            self.username = username
            self.displayName = displayName
            self.avatarURL = profile.profileImageUrl
            self.showHabitsOnPublicProfile = profile.showHabitsOnPublicProfile
            self.isPremium = profile.isPremium
            let hasName = !(username.isEmpty && displayName.isEmpty)
            withAnimation(.easeInOut(duration: 0.2)) {
                self.isNameLoaded = hasName || self.isNameLoaded
            }
            avatarStore.upsert(
                userId: userId.supabaseString,
                url: profile.profileImageUrl,
                username: username,
                displayName: displayName
            )
        } catch is CancellationError {
            return
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    private func loadMetrics() async {
        do {
            try await fetchMetrics()
        } catch {
            // Treat both Swift task cancellation and URLSession-level
            // `URLError.cancelled` as benign so we don't spam logs.
            guard !isBenignCancellation(error) else { return }
            #if DEBUG
                print("⚠️ [PublicProfileViewModel] loadMetrics failed: \(error.localizedDescription)")
            #endif
        }
    }

    // MARK: - Metrics helpers
    private func fetchMetrics() async throws {
        async let completionsTask = dashboardService.fetchHabitCompletionCount(userId: userId)
        async let profileTask = profileService.fetchProfile(id: userId)

        let (count, profile) = try await (completionsTask, profileTask)
        self.habitsDone = count
        self.streakDays = profile?.stats.loginStreak ?? 0
    }

    // MARK: - Setup Groups
    private func loadSetupGroups() async {
        do {
            self.setupGroups = try await dashboardService.fetchPublicSetupGroups(
                userId: userId,
                viewerId: authStore.currentUser?.id
            )
        } catch {
            // Ignore "expected" cancellation paths (e.g. navigating away)
            // and keep any previously loaded setup groups.
            guard !isBenignCancellation(error) else { return }
#if DEBUG
            print("⚠️ [PublicProfileViewModel] loadSetupGroups failed: \(error.localizedDescription)")
#endif
        }
    }

    // Note: normalizedTitle() moved to String.orDefault() extension in Core/Utils/String+Extensions.swift

    /// Returns true for cancellation-style errors where it's safe to silently
    /// bail out without treating the load as a hard failure.
    private func isBenignCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return true
        }
        return false
    }

    // MARK: - Copy Habit
    
    /// Loads full habit data for copying to the current user's account.
    /// Returns a HabitDraft without existingHabitId so it creates a new habit.
    func loadHabitForCopy(habitId: UUID) async throws -> HabitDraft {
        // Fetch all data at once using standard fetchHabit (which joins everything)
        let habit = try await dashboardService.fetchHabit(id: habitId)
        
        var draft = HabitDraft(
            existingHabitId: nil, // Copying creates a NEW habit
            name: habit.title,
            emoji: habit.emoji,
            type: habit.habitType,
            selectedDays: habit.recurrence.days,
            timezone: habit.timezone,
            visionId: habit.visionGroupId
        )
        
        // Parse schedule data
        if let schedule = habit.schedule {
            draft.fromTime = schedule.fromTime.toDateComponents()
            draft.toTime = schedule.toTime.toDateComponents()
        }
        
        // Parse timer data
        if let timer = habit.timer {
            draft.durationSeconds = timer.durationSeconds
        }
        
        // Parse track goal data
        if let track = habit.trackGoal {
            draft.goalValue = track.goalValue
            draft.goalUnit = track.goalUnit
            draft.goalEnabled = track.goalValue > 1 || track.goalUnit != HabitUnit.times.rawValue
        }
        
        // Default to all days if empty
        if draft.selectedDays.isEmpty {
            draft.selectedDays = Set(1...7)
        }
        
        // Parse reminder data (copying first one if exists)
        if let reminder = habit.reminders.first {
            draft.reminderOn = reminder.enabled
            draft.reminderAt = reminder.atTime.toDateComponents()
        }
        
        return draft
    }
    
    // MARK: - Friend/Block/Report Actions
    
    /// Check and update friendship status with this user
    func checkFriendshipStatus() async {
        do {
            let status = try await friendsService.getFriendshipStatus(with: userId)
            self.isFriend = (status == "accepted")
            self.isBlocked = (status == "blocked")
        } catch {
            #if DEBUG
            print("⚠️ [PublicProfileVM] checkFriendshipStatus failed: \(error)")
            #endif
        }
    }
    
    /// Remove this user as a friend
    func removeFriend() async throws {
        try await friendsService.remove(friendUserId: userId)
        self.isFriend = false
    }
    
    /// Block this user
    func blockUser() async throws {
        try await friendsService.blockUser(userId)
        self.isBlocked = true
        self.isFriend = false
    }
    
    /// Report this user for abusive behavior
    func reportUser(reason: String, details: String? = nil) async throws {
        try await friendsService.reportUser(userId, reason: reason, details: details)
    }
}

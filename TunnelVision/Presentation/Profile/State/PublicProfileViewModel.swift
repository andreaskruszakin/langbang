import Foundation
import SwiftUI
import Observation

struct PublicProfilePrefill: Equatable {
    let username: String?
    let displayName: String?
    let avatarURL: String?
}

@MainActor
@Observable
final class PublicProfileViewModel {
    private(set) var userId: UUID

    var displayName: String = ""
    var username: String = ""
    var avatarURL: String?
    var streakDays: Int = 0
    var habitsDone: Int = 0
    var setupGroups: [ProfileSetupGroup] = []
    var isLoading: Bool = false
    var errorMessage: String?
    var isNameLoaded: Bool = false
    var showHabitsOnPublicProfile: Bool = true
    var isPremium: Bool = false
    var isFriend: Bool = false
    var isBlocked: Bool = false

    private let authStore: AuthStoreProtocol
    private let profileService: ProfileServiceProtocol
    private let friendsService: FriendsServiceProtocol
    private let habitStats: HabitStatsServiceProtocol
    private let avatarStore: AvatarStoreProtocol
    private let dashboardService: ProfileDashboardServiceProtocol
    private let subscriptionManager: SubscriptionManagerProtocol

    init(
        userId: UUID,
        authStore: AuthStoreProtocol,
        profileService: ProfileServiceProtocol,
        friendsService: FriendsServiceProtocol,
        habitStats: HabitStatsServiceProtocol,
        avatarStore: AvatarStoreProtocol,
        dashboardService: ProfileDashboardServiceProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        prefill: PublicProfilePrefill? = nil
    ) {
        self.userId = userId
        self.authStore = authStore
        self.profileService = profileService
        self.friendsService = friendsService
        self.habitStats = habitStats
        self.avatarStore = avatarStore
        self.dashboardService = dashboardService
        self.subscriptionManager = subscriptionManager
        applyPrefill(prefill)
        prefillFromAvatarCache()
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

        let profile = await loadProfile()
        await loadMetrics(profile: profile)
        
        if showHabitsOnPublicProfile {
            await loadSetupGroups()
        } else {
            self.setupGroups = []
        }
    }

    private func prefillFromAvatarCache() {
        let key = userId.uuidString.lowercased()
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
            userId: userId.uuidString.lowercased(),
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

    @discardableResult
    private func loadProfile() async -> AppUser? {
        do {
            guard let profile = try await profileService.fetchProfile(id: userId) else {
                return nil
            }
            let username = profile.username.trimmed
            let displayName = profile.displayName.trimmed
            self.username = username
            self.displayName = displayName
            self.avatarURL = profile.profileImageUrl
            self.showHabitsOnPublicProfile = profile.showHabitsOnPublicProfile
            self.isPremium = profile.isPremium
            if let dayStreak = profile.stats.dayStreak {
                self.streakDays = dayStreak
            } else if let loginStreak = profile.stats.loginStreak {
                self.streakDays = loginStreak
            }
            if let habitsDone = profile.stats.habitsDone {
                self.habitsDone = habitsDone
            }
            let hasName = !(username.isEmpty && displayName.isEmpty)
            withAnimation(.easeInOut(duration: 0.2)) {
                self.isNameLoaded = hasName || self.isNameLoaded
            }
            avatarStore.upsert(
                userId: userId.uuidString.lowercased(),
                url: profile.profileImageUrl,
                username: username,
                displayName: displayName
            )
            return profile
        } catch is CancellationError {
            return nil
        } catch {
            self.errorMessage = error.localizedDescription
            return nil
        }
    }

    private func loadMetrics(profile: AppUser?) async {
        do {
            try await fetchMetrics(profile: profile)
        } catch {
            guard !isBenignCancellation(error) else { return }
        }
    }

    private func fetchMetrics(profile: AppUser?) async throws {
        let isViewingOwnProfile = authStore.session?.userId == userId

        do {
            if isViewingOwnProfile {
                self.streakDays = try await habitStats.dayStreak(for: userId, asOf: Date.now)
            } else {
                self.streakDays = profile?.stats.dayStreak ?? profile?.stats.loginStreak ?? 0
            }
        } catch {
            self.streakDays = profile?.stats.dayStreak ?? profile?.stats.loginStreak ?? 0
        }

        if isViewingOwnProfile {
            do {
                self.habitsDone = try await dashboardService.fetchHabitCompletionCount(userId: userId)
            } catch {
                if let fallbackHabitsDone = profile?.stats.habitsDone {
                    self.habitsDone = fallbackHabitsDone
                } else {
                    throw error
                }
            }
            return
        }

        if let publicHabitsDone = profile?.stats.habitsDone, publicHabitsDone > 0 {
            self.habitsDone = publicHabitsDone
            return
        }

        do {
            self.habitsDone = try await dashboardService.fetchPublicHabitCompletionCount(userId: userId)
        } catch {
            if let fallbackHabitsDone = profile?.stats.habitsDone {
                self.habitsDone = fallbackHabitsDone
            } else {
                throw error
            }
        }
    }

    private func loadSetupGroups() async {
        do {
            self.setupGroups = try await dashboardService.fetchPublicSetupGroups(
                userId: userId,
                viewerId: authStore.session?.userId
            )
        } catch {
            guard !isBenignCancellation(error) else { return }
        }
    }

    private func isBenignCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return true
        }
        return false
    }

    func loadHabitForCopy(habitId: UUID) async throws -> HabitDraft {
        let habit = try await dashboardService.fetchHabit(id: habitId)
        
        var draft = HabitDraft(
            existingHabitId: nil,
            name: habit.title,
            emoji: habit.emoji,
            type: habit.habitType,
            selectedDays: habit.recurrence.days,
            timezone: habit.timezone,
            visionId: habit.visionGroupId
        )
        
        if let schedule = habit.schedule {
            draft.fromTime = schedule.fromTime.toDateComponents()
            draft.toTime = schedule.toTime.toDateComponents()
        }
        
        if let timer = habit.timer {
            draft.durationSeconds = timer.durationSeconds
        }
        
        if let track = habit.trackGoal {
            draft.goalValue = track.goalValue
            draft.goalUnit = track.goalUnit
            draft.goalEnabled = track.goalValue > 1 || track.goalUnit != HabitUnit.times.rawValue
        }
        
        if draft.selectedDays.isEmpty {
            draft.selectedDays = Set(1...7)
        }
        
        if let reminder = habit.reminders.first {
            draft.reminderOn = reminder.enabled
            draft.reminderAt = reminder.atTime.toDateComponents()
        }
        
        return draft
    }

    func canCopyHabitToCurrentAccount() async -> Bool {
        let currentHabitCount = await subscriptionManager.fetchHabitCount()
        return subscriptionManager.canCreateHabit(currentCount: currentHabitCount)
    }
    
    func checkFriendshipStatus() async {
        do {
            let status = try await friendsService.getFriendshipStatus(with: userId)
            self.isFriend = (status == "accepted")
            self.isBlocked = (status == "blocked")
        } catch {
        }
    }
    
    func removeFriend() async throws {
        try await friendsService.remove(friendUserId: userId)
        self.isFriend = false
    }
    
    func blockUser() async throws {
        try await friendsService.blockUser(userId)
        self.isBlocked = true
        self.isFriend = false
    }
    
    func reportUser(reason: String, details: String? = nil) async throws {
        try await friendsService.reportUser(userId, reason: reason, details: details)
    }
}

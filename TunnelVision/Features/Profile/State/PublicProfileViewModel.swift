import Foundation
import SwiftUI

struct PublicProfilePrefill: Equatable {
    let username: String?
    let displayName: String?
    let avatarURL: String?
}

@MainActor
final class PublicProfileViewModel: ObservableObject {
    struct SetupItem: Identifiable, Equatable {
        let id: UUID
        let emoji: String
        let title: String
        let subtitle: String
        let habitType: HabitType?
    }

    struct SetupGroup: Identifiable, Equatable {
        let id: UUID
        let title: String
        let emoji: String?
        let items: [SetupItem]
    }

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

    private let manager = SupabaseManager.shared
    
    private lazy var friendsService = FriendsService(
        friendRepository: manager.repositoryRegistry.friendRepository,
        profileRepository: manager.repositoryRegistry.profileRepository,
        sessionProvider: manager.authStore
    )
    private let analytics: AnalyticsServiceProtocol
    private let avatarStore: AvatarStore
    private let habitRepository: HabitRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol

    init(
        userId: UUID,
        habitRepository: HabitRepositoryProtocol? = nil,
        profileRepository: ProfileRepositoryProtocol? = nil,
        visionRepository: VisionRepositoryProtocol? = nil,
        analytics: AnalyticsServiceProtocol? = nil,
        avatarStore: AvatarStore,
        prefill: PublicProfilePrefill? = nil
    ) {
        let supabase = SupabaseManager.shared
        self.userId = userId
        
        if let habitRepository {
            self.habitRepository = habitRepository
        } else {
            self.habitRepository = supabase.repositoryRegistry.habitRepository
        }
        
        if let profileRepository {
            self.profileRepository = profileRepository
        } else {
            self.profileRepository = supabase.repositoryRegistry.profileRepository
        }
        
        if let visionRepository {
            self.visionRepository = visionRepository
        } else {
            self.visionRepository = supabase.repositoryRegistry.visionRepository
        }
        
        if let analytics {
            self.analytics = analytics
        } else {
            self.analytics = AnalyticsService.shared
        }
        
        self.avatarStore = avatarStore
        applyPrefill(prefill)
        prefillFromAvatarCache()
    }

    convenience init(
        userId: UUID,
        habitRepository: HabitRepositoryProtocol? = nil,
        profileRepository: ProfileRepositoryProtocol? = nil,
        visionRepository: VisionRepositoryProtocol? = nil,
        analytics: AnalyticsServiceProtocol? = nil,
        prefill: PublicProfilePrefill? = nil
    ) {
        self.init(
            userId: userId,
            habitRepository: habitRepository,
            profileRepository: profileRepository,
            visionRepository: visionRepository,
            analytics: analytics,
            avatarStore: .shared,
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
        AvatarStore.shared.upsert(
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
            guard let profile = try await manager.profileService.fetchProfile(id: userId) else {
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
            AvatarStore.shared.upsert(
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
            try await fetchMetricsFromView()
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
    private func fetchMetricsFromView() async throws {
        // Run both queries in parallel
        async let completionsTask = self.habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: nil)
        async let profile = self.profileRepository.fetchProfile(id: userId)
        
        // Await both results
        let (completions, userProfile) = try await (completionsTask, profile)
        
        self.habitsDone = completions.count
        self.streakDays = userProfile.stats.loginStreak ?? 0
    }

    // MARK: - Setup Groups
    private func loadSetupGroups() async {
        do {
            async let groupsTask = self.visionRepository.fetchVisionGroups(userId: userId)
            async let habitsTask = self.habitRepository.fetchHabits(userId: userId)

            let (groups, habits) = try await (groupsTask, habitsTask)
            
            // Filter habits based on visibility (viewer's perspective)
            let visibleHabits = habits.filter { h in
                if h.userId == manager.authStore.currentUser?.id { return true }
                return h.visibility == .public
            }

            let groupsById = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
            var groupedItems: [UUID: [SetupItem]] = [:]
            var ungrouped: [SetupItem] = []

            for habit in visibleHabits {
                let subtitle = makeSubtitle(habit: habit)
                
                let item = SetupItem(
                    id: habit.id,
                    emoji: habit.emoji,
                    title: habit.title,
                    subtitle: subtitle,
                    habitType: habit.habitType
                )
                if let groupId = habit.visionGroupId, groupsById[groupId] != nil {
                    groupedItems[groupId, default: []].append(item)
                } else {
                    ungrouped.append(item)
                }
            }

            var result: [SetupGroup] = groups.map { group in
                SetupGroup(
                    id: group.id,
                    title: normalizedTitle(group.name, fallback: "Vision"),
                    emoji: group.emoji,
                    items: groupedItems[group.id] ?? []
                )
            }.filter { !$0.items.isEmpty }

            if !ungrouped.isEmpty {
                result.append(
                    SetupGroup(
                        id: UUID(),
                        title: "Other",
                        emoji: nil,
                        items: ungrouped
                    )
                )
            }

            self.setupGroups = result
        } catch {
            // Ignore "expected" cancellation paths (e.g. navigating away)
            // and keep any previously loaded setup groups.
            guard !isBenignCancellation(error) else { return }
#if DEBUG
            print("⚠️ [PublicProfileViewModel] loadSetupGroups failed: \(error.localizedDescription)")
#endif
        }
    }

    private func normalizedTitle(_ raw: String?, fallback: String) -> String {
        let trimmed = raw?.trimmed ?? ""
        return trimmed.isEmpty ? fallback : trimmed
    }

    /// Returns true for cancellation-style errors where it's safe to silently
    /// bail out without treating the load as a hard failure.
    private func isBenignCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return true
        }
        return false
    }

    private func makeSubtitle(habit: Habit) -> String {
        let dayPrefix = daySummary(habit: habit)
        switch habit.habitType {
        case .schedule:
            if let schedule = habit.schedule { 
                return "\(dayPrefix), \(hm(from: schedule.fromTime.asString)) – \(hm(from: schedule.toTime.asString))" 
            }
            return dayPrefix
        case .track:
            if let goal = habit.trackGoal { return "\(dayPrefix), \(goal.goalValue) \(unitLabel(goal.goalUnit))" }
            return dayPrefix
        case .timer:
            if let timer = habit.timer { return "\(dayPrefix), \(TimeFormatters.prettyHM(timer.durationSeconds))" }
            return dayPrefix
        }
    }

    private func daySummary(habit: Habit) -> String {
        switch habit.recurrence.frequency {
        case .daily:
            return "Every day"
        case .weekdays:
            return "Weekdays"
        case .weekends:
            return "Weekends"
        case .weekly:
            return "Weekly"
        case .custom:
            let days = habit.recurrence.days
            if days.isEmpty { return "Custom" }
            let labels: [Int: String] = [1: "Mon", 2: "Tue", 3: "Wed", 4: "Thu", 5: "Fri", 6: "Sat", 7: "Sun"]
            return days.sorted().compactMap { labels[$0] }.joined(separator: ", ")
        case .none:
            return "No schedule"
        }
    }

    private func hm(from timeString: String) -> String {
        let components = timeString.split(separator: ":")
        if components.count >= 2 {
            return "\(components[0]):\(components[1])"
        }
        return timeString
    }

    private func unitLabel(_ unit: String) -> String {
        let trimmed = unit.trimmed
        return trimmed.isEmpty ? "units" : trimmed
    }
    
    // MARK: - Copy Habit
    
    /// Loads full habit data for copying to the current user's account.
    /// Returns a HabitDraft without existingHabitId so it creates a new habit.
    func loadHabitForCopy(habitId: UUID) async throws -> HabitDraft {
        // Fetch all data at once using standard fetchHabit (which joins everything)
        let habit = try await self.habitRepository.fetchHabit(id: habitId)
        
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



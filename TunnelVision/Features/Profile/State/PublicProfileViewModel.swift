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
        socialRepository: manager.repositoryRegistry.socialRepository,
        profileRepository: manager.repositoryRegistry.profileRepository,
        getCurrentUserId: { [weak self] in
            SupabaseManager.shared.currentUser?.id
        }
    )
    private let analytics: AnalyticsServiceProtocol
    private let avatarStore: AvatarStore
    private let habitRepository: HabitRepositoryProtocol
    private let profileRepository: ProfileRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol

    init(
        userId: UUID,
        habitRepository: HabitRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.habitRepository,
        profileRepository: ProfileRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.profileRepository,
        visionRepository: VisionRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.visionRepository,
        analytics: AnalyticsServiceProtocol = AnalyticsService.shared,
        avatarStore: AvatarStore,
        prefill: PublicProfilePrefill? = nil
    ) {
        self.userId = userId
        self.habitRepository = habitRepository
        self.profileRepository = profileRepository
        self.visionRepository = visionRepository
        self.analytics = analytics
        self.avatarStore = avatarStore
        applyPrefill(prefill)
        prefillFromAvatarCache()
    }

    convenience init(
        userId: UUID,
        habitRepository: HabitRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.habitRepository,
        profileRepository: ProfileRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.profileRepository,
        visionRepository: VisionRepositoryProtocol = SupabaseManager.shared.repositoryRegistry.visionRepository,
        analytics: AnalyticsServiceProtocol = AnalyticsService.shared,
        prefill: PublicProfilePrefill? = nil
    ) {
        self.init(userId: userId, habitRepository: habitRepository, profileRepository: profileRepository, visionRepository: visionRepository, analytics: analytics, avatarStore: .shared, prefill: prefill)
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
        let key = userId.uuidString.lowercased()
        if let record = avatarStore.record(for: key) {
            applyAvatarRecord(record)
        }
    }

    private func applyPrefill(_ prefill: PublicProfilePrefill?) {
        guard let prefill else { return }
        let trimmedDisplay = prefill.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let trimmedUsername = prefill.username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmedDisplay.isEmpty { self.displayName = trimmedDisplay }
        if !trimmedUsername.isEmpty { self.username = trimmedUsername }
        if let url = prefill.avatarURL, !url.isEmpty { self.avatarURL = url }
        if !(self.displayName.isEmpty && self.username.isEmpty) {
            self.isNameLoaded = true
        }
        AvatarStore.shared.upsert(
            userId: userId.uuidString.lowercased(),
            url: prefill.avatarURL,
            username: prefill.username,
            displayName: prefill.displayName
        )
    }

    private func applyAvatarRecord(_ record: AvatarRecord) {
        let trimmedDisplay = record.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let trimmedUsername = record.username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if !trimmedDisplay.isEmpty { self.displayName = trimmedDisplay }
        if !trimmedUsername.isEmpty { self.username = trimmedUsername }
        if let url = record.profileImageURL, !url.isEmpty { self.avatarURL = url }

        if !(self.displayName.isEmpty && self.username.isEmpty) {
            self.isNameLoaded = true
        }
    }

    private func loadProfile() async {
        #if DEBUG
        print("📌 [PublicProfileViewModel] loading profile for: \(userId.uuidString.lowercased())")
        #endif
        do {
            guard let profile = try await manager.profileService.fetchProfile(id: userId) else {
                return
            }
            let username = profile.username.trimmingCharacters(in: .whitespacesAndNewlines)
            let displayName = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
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
                userId: userId.uuidString.lowercased(),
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
        async let habitsRows = self.habitRepository.fetchAllCompletedHabits(userId: userId)
        async let stats = self.profileRepository.fetchUserStats(userId: userId)
        
        // Await both results
        let (rows, userStats) = try await (habitsRows, stats)
        
        self.habitsDone = rows.count
        self.streakDays = userStats?.loginStreak ?? 0
    }

    // MARK: - Setup Groups
    private func loadSetupGroups() async {
        do {
            async let groupsTask = self.visionRepository.fetchVisionGroups(userId: userId, orderDescending: true)
            async let habitsTask = self.habitRepository.fetchPublicHabits(userId: userId)

            let (groups, habits) = try await (groupsTask, habitsTask)
            
            // Rely on RLS/visibility policies at the database level – this list
            // already reflects what the viewer is allowed to see.
            let visibleHabits = habits

            let habitIds = visibleHabits.map { $0.id.uuidString.lowercased() }
            var scheduleByHabit: [UUID: DBHabitSchedule] = [:]
            var timerByHabit: [UUID: DBHabitTimer] = [:]
            var trackByHabit: [UUID: DBHabitTrackGoal] = [:]
            var recurrenceByHabit: [UUID: DBHabitRecurrence] = [:]
            var daysByHabit: [UUID: [Int16]] = [:]

            if !habitIds.isEmpty {
                async let schedRes = self.habitRepository.fetchHabitSchedules(habitIds: habitIds)
                async let timerRes = self.habitRepository.fetchHabitTimers(habitIds: habitIds)
                async let trackRes = self.habitRepository.fetchHabitTrackGoals(habitIds: habitIds)
                async let recurrenceRes = self.habitRepository.fetchHabitRecurrences(habitIds: habitIds)
                async let daysRes = self.habitRepository.fetchHabitRecurrenceDays(habitIds: habitIds)

                let (schedules, timers, tracks, recurrences, dayRows) = try await (schedRes, timerRes, trackRes, recurrenceRes, daysRes)

                schedules.forEach { scheduleByHabit[$0.habit_id] = $0 }
                timers.forEach { timerByHabit[$0.habit_id] = $0 }
                tracks.forEach { trackByHabit[$0.habit_id] = $0 }
                recurrences.forEach { recurrenceByHabit[$0.habit_id] = $0 }
                dayRows.forEach { daysByHabit[$0.habit_id, default: []].append($0.dow) }
            }

            let groupsById = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
            var groupedItems: [UUID: [SetupItem]] = [:]
            var ungrouped: [SetupItem] = []

            for habit in visibleHabits {
                let subtitle = makeSubtitle(
                    frequency: habit.frequency_type,
                    habitType: habit.habit_type,
                    schedule: scheduleByHabit[habit.id],
                    timer: timerByHabit[habit.id],
                    track: trackByHabit[habit.id],
                    recurrence: recurrenceByHabit[habit.id],
                    days: daysByHabit[habit.id] ?? []
                )
                let habitType: HabitType? = {
                    switch habit.habit_type {
                    case .some(.schedule): return .schedule
                    case .some(.track): return .track
                    case .some(.timer): return .timer
                    case .none: return nil
                    }
                }()
                let item = SetupItem(
                    id: habit.id,
                    emoji: habit.emoji ?? "•",
                    title: habit.title ?? "Habit",
                    subtitle: subtitle,
                    habitType: habitType
                )
                if let groupId = habit.vision_group_id, groupsById[groupId] != nil {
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
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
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

    private func makeSubtitle(
        frequency: DBFrequencyType,
        habitType: DBHabitType?,
        schedule: DBHabitSchedule?,
        timer: DBHabitTimer?,
        track: DBHabitTrackGoal?,
        recurrence: DBHabitRecurrence?,
        days: [Int16]
    ) -> String {
        let dayPrefix = daySummary(recurrence: recurrence, fallback: frequency, days: days)
        switch habitType {
        case .some(.schedule):
            if let schedule { return "\(dayPrefix), \(hm(from: schedule.from_time)) – \(hm(from: schedule.to_time))" }
            return dayPrefix
        case .some(.track):
            if let goal = track { return "\(dayPrefix), \(goal.goal_value) \(unitLabel(goal.goal_unit))" }
            return dayPrefix
        case .some(.timer):
            if let timer { return "\(dayPrefix), \(prettyHM(timer.duration_seconds))" }
            return dayPrefix
        case .none:
            return dayPrefix
        }
    }

    private func daySummary(
        recurrence: DBHabitRecurrence?,
        fallback: DBFrequencyType,
        days: [Int16]
    ) -> String {
        let frequency = recurrence?.frequency ?? fallback
        switch frequency {
        case .daily:
            return "Every day"
        case .weekdays:
            return "Weekdays"
        case .weekends:
            return "Weekends"
        case .weekly:
            return "Weekly"
        case .custom:
            if days.isEmpty { return "Custom" }
            let labels: [Int16: String] = [1: "Mon", 2: "Tue", 3: "Wed", 4: "Thu", 5: "Fri", 6: "Sat", 7: "Sun"]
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
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "units" : trimmed
    }

    private func prettyHM(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
        return "\(minutes)m"
    }
    
    // MARK: - Copy Habit
    
    /// Loads full habit data for copying to the current user's account.
    /// Returns a HabitDraft without existingHabitId so it creates a new habit.
    func loadHabitForCopy(habitId: UUID) async throws -> HabitDraft {
        // Fetch all data in parallel
        async let habitResult = self.habitRepository.fetchHabit(id: habitId)
        async let scheduleResult = self.habitRepository.fetchHabitSchedule(habitId: habitId)
        async let timerResult = self.habitRepository.fetchHabitTimer(habitId: habitId)
        async let trackResult = self.habitRepository.fetchHabitTrackGoal(habitId: habitId)
        async let recurrenceResult = self.habitRepository.fetchHabitRecurrenceDays(habitIds: [habitId.uuidString.lowercased()])
        
        let (habitRes, scheduleRes, timerRes, trackRes, recurrenceRes) = try await (
            habitResult, scheduleResult, timerResult, trackResult, recurrenceResult
        )
        
        // Parse habit base data
        guard let habit = habitRes else {
            throw ServiceError.invalidPayload
        }
        
        let title = habit.title ?? ""
        let emoji = habit.emoji
        let habitTypeStr = habit.habit_type ?? "schedule"
        let timezone = habit.timezone
        
        let habitType: HabitType = {
            switch habitTypeStr {
            case "track": return .track
            case "timer": return .timer
            default: return .schedule
            }
        }()
        
        // Parse schedule data
        var fromTime: DateComponents?
        var toTime: DateComponents?
        if let schedule = scheduleRes {
            fromTime = parseTimeString(schedule.from_time)
            toTime = parseTimeString(schedule.to_time)
        }
        
        // Parse timer data
        var durationSeconds: Int?
        if let timer = timerRes {
            durationSeconds = timer.duration_seconds
        }
        
        // Parse track goal data
        var goalEnabled = false
        var goalValue: Int?
        var goalUnit: String?
        if let track = trackRes {
            goalValue = track.goal_value
            goalUnit = track.goal_unit
            goalEnabled = (goalValue ?? 1) > 1 || (goalUnit != nil && goalUnit != "times")
        }
        
        // Parse recurrence days
        var selectedDays: Set<Int> = []
        for dayRow in recurrenceRes {
            selectedDays.insert(Int(dayRow.dow))
        }
        if selectedDays.isEmpty {
            selectedDays = Set(1...7)
        }
        
        // Create draft WITHOUT existingHabitId so it creates a new habit
        // Also don't copy visionId - user will select their own vision
        return HabitDraft(
            existingHabitId: nil, // This makes it create a new habit
            name: title,
            emoji: emoji,
            type: habitType,
            selectedDays: selectedDays,
            reminderOn: false, // Don't copy reminder settings
            reminderAt: nil,
            timezone: timezone ?? TimeZone.current.identifier,
            visionId: nil, // User will select their own vision
            visionTag: nil,
            visionEmoji: nil,
            fromTime: fromTime,
            toTime: toTime,
            goalEnabled: goalEnabled,
            goalValue: goalValue,
            goalUnit: goalUnit,
            durationSeconds: durationSeconds
        )
    }
    
    private func parseTimeString(_ timeStr: String?) -> DateComponents? {
        guard let timeStr = timeStr else { return nil }
        let parts = timeStr.split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return nil }
        return DateComponents(hour: hour, minute: minute)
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



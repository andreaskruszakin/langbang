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
        client: manager.client,
        getCurrentUserId: { [weak self] in
            SupabaseManager.shared.currentUser?.id
        }
    )
    private let analytics: AnalyticsServiceProtocol
    private let avatarStore: AvatarStore

    init(
        userId: UUID,
        analytics: AnalyticsServiceProtocol = AnalyticsService.shared,
        avatarStore: AvatarStore,
        prefill: PublicProfilePrefill? = nil
    ) {
        self.userId = userId
        self.analytics = analytics
        self.avatarStore = avatarStore
        applyPrefill(prefill)
        prefillFromAvatarCache()
    }

    convenience init(
        userId: UUID,
        analytics: AnalyticsServiceProtocol = AnalyticsService.shared,
        prefill: PublicProfilePrefill? = nil
    ) {
        self.init(userId: userId, analytics: analytics, avatarStore: .shared, prefill: prefill)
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
        struct CompletionRow: Decodable { let day_key: String }
        struct ProfileRow: Decodable { let stats: UserStats? }
        
        let userIdString = userId.uuidString.lowercased()
        
        // Run both queries in parallel
        async let habitsResponse = manager.client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("user_id", value: userIdString)
            .eq("completed", value: true)
            .execute()
        
        async let profileResponse = manager.client
            .from("user_profiles")
            .select("stats")
            .eq("id", value: userIdString)
            .single()
            .execute()
        
        // Await both results
        let (habits, profile) = try await (habitsResponse, profileResponse)
        
        let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: habits.data)
        self.habitsDone = rows.count
        
        let profileData = try JSONDecoder.tv().decode(ProfileRow.self, from: profile.data)
        self.streakDays = profileData.stats?.loginStreak ?? 0
    }

    // MARK: - Setup Groups
    private func loadSetupGroups() async {
        do {
            let client = manager.client
            let userIdString = userId.uuidString.lowercased()

            async let groupsRes = client
                .from("vision_groups")
                .select()
                .eq("user_id", value: userIdString)
                .order("created_at", ascending: false)
                .execute()

            async let habitsRes = client
                .from("habits")
                .select("id,user_id,title,emoji,habit_type,frequency_type,vision_group_id,visibility")
                .eq("user_id", value: userIdString)
                .execute()

            let (groupsResponse, habitsResponse) = try await (groupsRes, habitsRes)
            let decoder = JSONDecoder.tv()

            // Decode minimal shapes needed for setup to avoid tight coupling to DB models
            struct GroupRow: Decodable {
                let id: UUID
                let name: String
                let emoji: String?
            }
            struct HabitRow: Decodable {
                let id: UUID
                let title: String?
                let emoji: String?
                let habit_type: DBHabitType?
                let frequency_type: DBFrequencyType
                let vision_group_id: UUID?
            }

            let groups = (try? decoder.decode([GroupRow].self, from: groupsResponse.data)) ?? []
            let habits = (try? decoder.decode([HabitRow].self, from: habitsResponse.data)) ?? []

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
                async let schedRes = client.from("habit_schedule").select().in("habit_id", values: habitIds).execute()
                async let timerRes = client.from("habit_timer").select().in("habit_id", values: habitIds).execute()
                async let trackRes = client.from("habit_track_goal").select().in("habit_id", values: habitIds).execute()
                async let recurrenceRes = client.from("habit_recurrences").select().in("habit_id", values: habitIds).execute()
                async let daysRes = client.from("habit_recurrence_days").select().in("habit_id", values: habitIds).execute()

                let (sched, timr, track, recur, days) = try await (schedRes, timerRes, trackRes, recurrenceRes, daysRes)
                let schedules = (try? decoder.decode([DBHabitSchedule].self, from: sched.data)) ?? []
                let timers = (try? decoder.decode([DBHabitTimer].self, from: timr.data)) ?? []
                let tracks = (try? decoder.decode([DBHabitTrackGoal].self, from: track.data)) ?? []
                let recurrences = (try? decoder.decode([DBHabitRecurrence].self, from: recur.data)) ?? []
                let dayRows = (try? decoder.decode([DBHabitRecurrenceDay].self, from: days.data)) ?? []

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
        let client = manager.client
        let habitIdStr = habitId.uuidString.lowercased()
        
        // Fetch all data in parallel
        async let habitResult = client.from("habits")
            .select("id,title,emoji,habit_type,timezone")
            .eq("id", value: habitIdStr)
            .single()
            .execute()
        
        async let scheduleResult = client.from("habit_schedule")
            .select("from_time,to_time")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()
        
        async let timerResult = client.from("habit_timer")
            .select("duration_seconds")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()
        
        async let trackResult = client.from("habit_track_goal")
            .select("goal_value,goal_unit")
            .eq("habit_id", value: habitIdStr)
            .limit(1)
            .execute()
        
        async let recurrenceResult = client.from("habit_recurrence_days")
            .select("dow")
            .eq("habit_id", value: habitIdStr)
            .execute()
        
        let (habitRes, scheduleRes, timerRes, trackRes, recurrenceRes) = try await (
            habitResult, scheduleResult, timerResult, trackResult, recurrenceResult
        )
        
        // Parse habit base data
        guard let habitDict = try JSONSerialization.jsonObject(with: habitRes.data) as? [String: Any] else {
            throw ServiceError.invalidPayload
        }
        
        let title = habitDict["title"] as? String ?? ""
        let emoji = habitDict["emoji"] as? String
        let habitTypeStr = habitDict["habit_type"] as? String ?? "schedule"
        let timezone = habitDict["timezone"] as? String
        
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
        if let scheduleArr = try? JSONSerialization.jsonObject(with: scheduleRes.data) as? [[String: Any]],
           let schedule = scheduleArr.first {
            fromTime = parseTimeString(schedule["from_time"] as? String)
            toTime = parseTimeString(schedule["to_time"] as? String)
        }
        
        // Parse timer data
        var durationSeconds: Int?
        if let timerArr = try? JSONSerialization.jsonObject(with: timerRes.data) as? [[String: Any]],
           let timer = timerArr.first {
            durationSeconds = timer["duration_seconds"] as? Int
        }
        
        // Parse track goal data
        var goalEnabled = false
        var goalValue: Int?
        var goalUnit: String?
        if let trackArr = try? JSONSerialization.jsonObject(with: trackRes.data) as? [[String: Any]],
           let track = trackArr.first {
            goalValue = track["goal_value"] as? Int
            goalUnit = track["goal_unit"] as? String
            goalEnabled = (goalValue ?? 1) > 1 || (goalUnit != nil && goalUnit != "times")
        }
        
        // Parse recurrence days
        var selectedDays: Set<Int> = []
        if let daysArr = try? JSONSerialization.jsonObject(with: recurrenceRes.data) as? [[String: Any]] {
            for dayRow in daysArr {
                if let dow = dayRow["dow"] as? Int {
                    selectedDays.insert(dow)
                } else if let dow = dayRow["dow"] as? Int16 {
                    selectedDays.insert(Int(dow))
                }
            }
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



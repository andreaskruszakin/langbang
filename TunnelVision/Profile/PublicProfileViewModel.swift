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
    @Published var posts: [ProfileViewModel.PostItem] = []
    @Published var setupGroups: [SetupGroup] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var isNameLoaded: Bool = false
    @Published var showHabitsOnPublicProfile: Bool = true

    private let manager = SupabaseManager.shared
    private let analytics: AnalyticsServiceProtocol
    private let avatarStore: AvatarStore
    private var habitMetaById: [UUID: HabitMeta] = [:]

    private struct HabitMeta {
        let habitId: UUID
        let habitTitle: String
        let habitEmoji: String?
        let visionGroupId: UUID
        let visionGroupName: String?
        let visionGroupEmoji: String?
    }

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
        // Load profile first to get privacy setting
        await loadProfile()
        await loadMetrics()
        await loadPosts()
        // Only load setup groups if privacy setting allows
        if showHabitsOnPublicProfile {
            await loadSetupGroups()
        } else {
            // Clear setup groups when privacy is ON
            await MainActor.run {
                self.setupGroups = []
            }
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

    private func loadPosts() async {
        guard !Task.isCancelled else { return }
        let models = await fetchUserPostsAsync(userId: userId)
        guard !Task.isCancelled else { return }
        let meta = await fetchHabitMeta(for: userId)

        let mapped: [ProfileViewModel.PostItem] = models.compactMap { m in
            guard let id = m.id else { return nil }
            return ProfileViewModel.PostItem(
                id: id,
                backURL: m.image_url_back,
                frontURL: m.image_url_front,
                likeCount: 0,
                createdAt: m.created_at ?? Date(),
                captureId: m.vision_capture_id,
                visionId: m.vision_id
            )
        }

        self.habitMetaById = meta
        self.posts = mapped
    }

    // MARK: - Setup (Vision groups + habits)
    private func fetchUserPostsAsync(userId: UUID) async -> [SupabaseManager.PostModel] {
        await withCheckedContinuation { continuation in
            manager.fetchUserPosts(userId: userId) { models, _ in
                continuation.resume(returning: models ?? [])
            }
        }
    }

    private func fetchHabitMeta(for ownerId: UUID) async -> [UUID: HabitMeta] {
        do {
            let response = try await manager.client
                .from("habits")
                .select("id,title,emoji,vision_group_id")
                .eq("user_id", value: ownerId.uuidString)
                .execute()
            let decoder = JSONDecoder.tv()
            struct Row: Decodable {
                let id: UUID
                let title: String?
                let emoji: String?
                let vision_group_id: UUID?
            }
            struct VisionGroupRow: Decodable {
                let id: UUID
                let name: String?
                let emoji: String?
            }
            let rows = try decoder.decode([Row].self, from: response.data)
            let groupIds = Array(Set(rows.compactMap { $0.vision_group_id }))
            var groupsById: [UUID: VisionGroupRow] = [:]
            if !groupIds.isEmpty {
                let groupResponse = try await manager.client
                    .from("vision_groups")
                    .select("id,name,emoji")
                    .in("id", values: groupIds.map { $0.uuidString.lowercased() })
                    .execute()
                let groupDecoder = JSONDecoder.tv()
                let groupRows = try groupDecoder.decode([VisionGroupRow].self, from: groupResponse.data)
                groupsById = Dictionary(uniqueKeysWithValues: groupRows.map { ($0.id, $0) })
            }

            var meta: [UUID: HabitMeta] = [:]
            for row in rows {
                let groupId = row.vision_group_id ?? row.id
                let trimmed = row.title?.trimmingCharacters(in: .whitespacesAndNewlines)
                let habitTitle = trimmed.flatMap { $0.isEmpty ? nil : $0 } ?? "Habit"
                let group = groupsById[groupId]
                meta[row.id] = HabitMeta(
                    habitId: row.id,
                    habitTitle: habitTitle,
                    habitEmoji: row.emoji,
                    visionGroupId: groupId,
                    visionGroupName: group?.name,
                    visionGroupEmoji: group?.emoji
                )
            }
            return meta
        } catch is CancellationError {
            return [:]
        } catch {
#if DEBUG
            print("⚠️ [PublicProfileViewModel] fetchHabitMeta failed: \(error.localizedDescription)")
#endif
            return [:]
        }
    }

    func makeEntry(for post: ProfileViewModel.PostItem) -> VisionFeedEntry {
        let user = VisionFeedEntry.User(
            id: userId,
            username: username,
            displayName: displayName.isEmpty ? username : displayName,
            avatarURL: avatarURL
        )

        let meta = habitMetaById[post.visionId]
        let visionName = meta?.visionGroupName ?? meta?.habitTitle ?? "Habit"
        let visionEmoji = meta?.visionGroupEmoji ?? meta?.habitEmoji
        let vision = VisionFeedEntry.Vision(
            id: post.visionId,
            name: visionName,
            emoji: visionEmoji
        )
        let visionGroupId = meta?.visionGroupId ?? post.visionId

        let panel = HabitPanel(
            id: post.id.uuidString,
            habitId: post.visionId,
            habitName: meta?.habitTitle ?? vision.name,
            backURL: post.backURL,
            frontURL: post.frontURL,
            createdAt: post.createdAt
        )

        return VisionFeedEntry(
            id: "\(post.id.uuidString)-public-profile",
            user: user,
            vision: vision,
            visionGroupId: visionGroupId,
            dateKey: VisionFeedMapping.dateKey(from: post.createdAt),
            captureId: post.captureId,
            panels: [panel],
            hasIncomplete: false,
            boostCount: 0,
            hasBoosted: false,
            lastEventAt: post.createdAt,
            isLiked: false,
            likeCount: post.likeCount,
            latestPostId: post.id
        )
    }

    // MARK: - Metrics helpers
    private func fetchMetricsFromView() async throws {
        struct CompletionRow: Decodable { let day_key: String }
        let response = try await manager.client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
        #if DEBUG
        if let json = String(data: response.data, encoding: .utf8) {
            print("ℹ️ [PublicProfileViewModel] metrics raw=\(json)")
        }
        #endif
        let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: response.data)
        let uniqueDays = Set(rows.map { $0.day_key })
        self.streakDays = uniqueDays.count
        self.habitsDone = rows.count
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
}



import Foundation
import SwiftUI

@MainActor
final class PublicProfileViewModel: ObservableObject {
    let userId: UUID

    struct SetupItem: Identifiable, Equatable { let id: UUID; let emoji: String; let title: String; let subtitle: String }
    struct SetupGroup: Identifiable, Equatable { let id: UUID; let title: String; let emoji: String?; let items: [SetupItem] }

    @Published var displayName: String = ""
    @Published var username: String = ""
    @Published var avatarURL: String?
    @Published var streakDays: Int = 0
    @Published var habitsDone: Int = 0
    @Published var visions: [ProfileViewModel.VisionSummary] = []
    @Published var posts: [ProfileViewModel.PostItem] = []
    @Published var setupGroups: [SetupGroup] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var isNameLoaded: Bool = false

    private let manager = SupabaseManager.shared
    private let analytics: AnalyticsServiceProtocol
    private let visionsService: VisionServiceProtocol
    private var habitMetaById: [UUID: HabitMeta] = [:]

    private struct HabitMeta {
        let habitId: UUID
        let habitTitle: String
        let habitEmoji: String?
        let visionGroupId: UUID
        let visionGroupName: String?
        let visionGroupEmoji: String?
    }

    init(userId: UUID,
         analytics: AnalyticsServiceProtocol = AnalyticsService.shared,
         visionsService: VisionServiceProtocol = VisionService.shared) {
        self.userId = userId
        self.analytics = analytics
        self.visionsService = visionsService
    }

    func onAppear() { Task { await loadAll() } }
    func refresh() { Task { await loadAll(force: true) } }

    private func loadAll(force: Bool = false) async {
        if isLoading { return }
        isLoading = true
        defer { isLoading = false }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadProfile() }
            group.addTask { await self.loadVisionsProgress() }
            group.addTask { await self.loadPosts() }
            group.addTask { await self.loadMetrics() }
            group.addTask { await self.loadSetupGroups() }
        }
    }

    private func loadProfile() async {
        do {
            let p = try await manager.profileService.fetchProfile(id: userId)
            let username = p?.username.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let displayName = p?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            self.username = username
            self.displayName = displayName
            self.avatarURL = p?.profileImageUrl
            let hasName = !(username.isEmpty && displayName.isEmpty)
            withAnimation(.easeInOut(duration: 0.2)) {
                self.isNameLoaded = hasName
            }
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    private func loadVisionsProgress() async {
        do {
            let items = try await visionsService.fetchUserVisions(userId)
            let summaries: [ProfileViewModel.VisionSummary] = items.prefix(2).map { v in
                let total = 5
                let completed = min(total, max(0, Int(round(v.progress * Double(total)))))
                return ProfileViewModel.VisionSummary(id: v.id, title: v.title, emoji: v.emoji, completed: completed, total: total)
            }
            self.visions = summaries
        } catch { }
    }

    private func loadMetrics() async {
        do {
            async let s = analytics.dayStreak(for: userId)
            async let h = analytics.habitsDoneToday(for: userId)
            let (streak, done) = try await (s, h)
            self.streakDays = streak
            self.habitsDone = done
        } catch { }
    }

    private func loadPosts() async {
        let models = await fetchUserPostsAsync(userId: userId)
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

    private func loadSetupGroups() async {
        do {
            let client = manager.client

            // 1) Fetch vision groups for the user
            async let groupsRes = client
                .from("vision_groups")
                .select()
                .eq("user_id", value: userId.uuidString)
                .order("created_at", ascending: false)
                .execute()

            // 2) Fetch all habits for the user (public or private; public profiles should ideally filter to public)
            async let habitsRes = client
                .from("habits")
                .select("id,user_id,title,emoji,habit_type,frequency_type,vision_group_id,visibility")
                .eq("user_id", value: userId.uuidString)
                .execute()

            let (groupsResponse, habitsResponse) = try await (groupsRes, habitsRes)
            let decoder = JSONDecoder.tv()
            let groups = (try? decoder.decode([DBVisionGroup].self, from: groupsResponse.data)) ?? []
            let habits = (try? decoder.decode([DBHabit].self, from: habitsResponse.data)) ?? []

            // Optional visibility filter for public profile
            let visibleHabits: [DBHabit] = habits.filter { h in
                if let vis = h.visibility { return vis == .public }
                return true
            }

            let habitIds = visibleHabits.map { $0.id.uuidString }
            var scheduleByHabit: [UUID: DBHabitSchedule] = [:]
            var timerByHabit: [UUID: DBHabitTimer] = [:]
            var trackByHabit: [UUID: DBHabitTrackGoal] = [:]
            var recByHabit: [UUID: DBHabitRecurrence] = [:]
            var daysByHabit: [UUID: [Int16]] = [:]

            if !habitIds.isEmpty {
                // Fetch type payloads & recurrences concurrently
                async let schedRes = client.from("habit_schedule").select().in("habit_id", values: habitIds).execute()
                async let timerRes = client.from("habit_timer").select().in("habit_id", values: habitIds).execute()
                async let trackRes = client.from("habit_track_goal").select().in("habit_id", values: habitIds).execute()
                async let recRes = client.from("habit_recurrences").select().in("habit_id", values: habitIds).execute()
                async let daysRes = client.from("habit_recurrence_days").select().in("habit_id", values: habitIds).execute()

                let (sched, timr, trak, recr, days) = try await (schedRes, timerRes, trackRes, recRes, daysRes)
                let schedules = (try? decoder.decode([DBHabitSchedule].self, from: sched.data)) ?? []
                let timers = (try? decoder.decode([DBHabitTimer].self, from: timr.data)) ?? []
                let tracks = (try? decoder.decode([DBHabitTrackGoal].self, from: trak.data)) ?? []
                let recurrences = (try? decoder.decode([DBHabitRecurrence].self, from: recr.data)) ?? []
                let daysRows = (try? decoder.decode([DBHabitRecurrenceDay].self, from: days.data)) ?? []

                for s in schedules { scheduleByHabit[s.habit_id] = s }
                for t in timers { timerByHabit[t.habit_id] = t }
                for g in tracks { trackByHabit[g.habit_id] = g }
                for r in recurrences { recByHabit[r.habit_id] = r }
                for d in daysRows { daysByHabit[d.habit_id, default: []].append(d.dow) }
            }

            // Group habits under vision groups
            let groupsById = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
            var grouped: [UUID: [SetupItem]] = [:]
            var ungrouped: [SetupItem] = []

            for h in visibleHabits {
                let subtitle = makeSubtitle(habit: h,
                                            schedule: scheduleByHabit[h.id],
                                            timer: timerByHabit[h.id],
                                            track: trackByHabit[h.id],
                                            recurrence: recByHabit[h.id],
                                            days: daysByHabit[h.id] ?? [])
                let item = SetupItem(id: h.id, emoji: h.emoji ?? "•", title: h.title ?? "Habit", subtitle: subtitle)
                if let gid = h.vision_group_id, groupsById[gid] != nil {
                    grouped[gid, default: []].append(item)
                } else {
                    ungrouped.append(item)
                }
            }

            // Compose resulting groups; keep original order from query
            var result: [SetupGroup] = groups.map { g in
                SetupGroup(id: g.id, title: g.name, emoji: g.emoji, items: grouped[g.id] ?? [])
            }
            if !ungrouped.isEmpty {
                result.append(SetupGroup(id: UUID(), title: "Other", emoji: nil, items: ungrouped))
            }

            self.setupGroups = result
        } catch {
            // Fail softly
            self.setupGroups = []
        }
    }

    private func makeSubtitle(habit: DBHabit,
                              schedule: DBHabitSchedule?,
                              timer: DBHabitTimer?,
                              track: DBHabitTrackGoal?,
                              recurrence: DBHabitRecurrence?,
                              days: [Int16]) -> String {
        let dayPrefix = daySummary(recurrence: recurrence, fallback: habit.frequency_type, days: days)
        switch habit.habit_type {
        case .some(.schedule):
            if let s = schedule { return "\(dayPrefix), \(hm(from: s.from_time)) – \(hm(from: s.to_time))" }
            return dayPrefix
        case .some(.track):
            if let g = track { return "\(dayPrefix), \(g.goal_value) \(unitLabel(g.goal_unit))" }
            return dayPrefix
        case .some(.timer):
            if let t = timer { return "\(dayPrefix), \(prettyHM(t.duration_seconds))" }
            return dayPrefix
        case .none:
            return dayPrefix
        }
    }

    private func daySummary(recurrence: DBHabitRecurrence?, fallback: DBFrequencyType, days: [Int16]) -> String {
        let freq = recurrence?.frequency ?? fallback
        switch freq {
        case .daily: return "Every day"
        case .weekdays: return "Weekdays"
        case .weekends: return "Weekends"
        case .weekly: return "Weekly"
        case .custom:
            if days.isEmpty { return "Custom" }
            let map: [Int16: String] = [1:"Mon",2:"Tue",3:"Wed",4:"Thu",5:"Fri",6:"Sat",7:"Sun"]
            return days.sorted().compactMap { map[$0] }.joined(separator: ", ")
        case .none: return "No schedule"
        }
    }

    private func hm(from timeString: String) -> String {
        // Expecting HH:mm or HH:mm:ss
        let comps = timeString.split(separator: ":")
        if comps.count >= 2 { return "\(comps[0]):\(comps[1])" }
        return timeString
    }

    private func unitLabel(_ unit: String) -> String {
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "units" : trimmed
    }

    private func prettyHM(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        if h > 0 { return m > 0 ? "\(h)h \(m)m" : "\(h)h" }
        return "\(m)m"
    }
}



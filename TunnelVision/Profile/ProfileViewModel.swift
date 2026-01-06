import Foundation
import SwiftUI
import Combine

@MainActor
final class ProfileViewModel: ObservableObject {
    struct VisionSummary: Identifiable, Equatable {
        let id: UUID
        let title: String
        let emoji: String
        let completed: Int
        let total: Int

        var progressRatio: Double {
            guard total > 0 else { return 0 }
            return min(max(Double(completed) / Double(total), 0), 1)
        }

        var progressText: String {
            "\(completed)/\(total) habits"
        }
    }

    struct PostItem: Identifiable, Equatable {
        let id: UUID
        let backURL: String
        let frontURL: String?
        let likeCount: Int
        let createdAt: Date
        let captureId: UUID?
        let visionId: UUID
    }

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

    private struct HabitMeta {
        let habitId: UUID
        let habitTitle: String
        let habitEmoji: String?
        let visionGroupId: UUID
        let visionGroupName: String?
        let visionGroupEmoji: String?
    }

    @Published var displayName: String = ""
    @Published var username: String = ""
    @Published var avatarURL: String?
    @Published var userId: String = ""
    @Published var streakDays: Int = 0
    @Published var habitsDone: Int = 0
    @Published var visions: [VisionSummary] = []
    @Published var posts: [PostItem] = []
    @Published var setupGroups: [SetupGroup] = []
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var isNameLoaded: Bool = false
    /// Bucketed percentile rank (1, 5, 10, 25, 50) or nil if bottom 50%
    @Published var percentileRank: Int?
    /// User's account creation date (for "member since" display)
    @Published var memberSinceDate: Date = Date()

    private let manager = SupabaseManager.shared
    private var cancellables: Set<AnyCancellable> = []
    private var habitMetaById: [UUID: HabitMeta] = [:]

    init() {
        bindProfileUpdates()
    }

    func onAppear() {
        if posts.isEmpty { Task { await loadAll() } }
    }

    func refresh() { Task { await loadAll(force: true) } }

    private func loadAll(force: Bool = false) async {
        isLoading = true
        defer { isLoading = false }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadProfile() }
            group.addTask { await self.loadVisionsProgress() }
            group.addTask { await self.loadPosts() }
            group.addTask { await self.loadMetrics() }
            group.addTask { await self.loadSetupGroups() }
            group.addTask { await self.loadPercentileRank() }
        }
    }

    private func loadProfile() async {
        if let p = manager.userProfile {
            await MainActor.run { apply(profile: p) }
        }
        guard let uid = manager.currentUser?.id else { return }
        do {
            let p = try await manager.profileService.fetchProfile(id: uid)
            await MainActor.run {
                if let p { apply(profile: p) }
            }
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    private func loadVisionsProgress() async {
        guard let uid = manager.currentUser?.id else {
            self.visions = []
            return
        }
        do {
            async let groupsTask = manager.client
                .from("vision_groups")
                .select("id,name,emoji,created_at")
                .eq("user_id", value: uid.uuidString.lowercased())
                .order("created_at", ascending: false)
                .execute()

            async let habitsTask = manager.client
                .from("habits")
                .select("id,vision_group_id")
                .eq("user_id", value: uid.uuidString.lowercased())
                .execute()

            async let statusesTask = manager.client
                .from("v_habits_in_progress")
                .select("habit_id,completed,day_key")
                .eq("user_id", value: uid.uuidString.lowercased())
                .eq("day_key", value: Date().tv_dayKey())
                .execute()

            let (groupsResponse, habitsResponse, statusesResponse) = try await (groupsTask, habitsTask, statusesTask)
            let decoder = JSONDecoder.tv()
            struct GroupRow: Decodable {
                let id: UUID
                let name: String?
                let emoji: String?
            }
            struct HabitRow: Decodable {
                let id: UUID
                let vision_group_id: UUID?
            }
            struct StatusRow: Decodable {
                let habit_id: UUID
                let completed: Bool?
            }
            let groups = try decoder.decode([GroupRow].self, from: groupsResponse.data)
            let habits = try decoder.decode([HabitRow].self, from: habitsResponse.data)
            let statuses = try decoder.decode([StatusRow].self, from: statusesResponse.data)

            var habitCounts: [UUID: Int] = [:]
            var habitGroupMap: [UUID: UUID] = [:]
            for habit in habits {
                let key = habit.vision_group_id ?? habit.id
                habitCounts[key, default: 0] += 1
                habitGroupMap[habit.id] = key
            }

            var completedCounts: [UUID: Int] = [:]
            for status in statuses where status.completed == true {
                if let group = habitGroupMap[status.habit_id] {
                    completedCounts[group, default: 0] += 1
                }
            }

            let summaries: [VisionSummary] = groups.compactMap { group in
                let title = normalizedTitle(group.name, fallback: "Vision")
                let emoji = (group.emoji?.isEmpty == false) ? group.emoji! : "✨"
                let total = habitCounts[group.id] ?? 0
                guard total > 0 else { return nil }
                let completed = min(total, completedCounts[group.id] ?? 0)
                return VisionSummary(
                    id: group.id,
                    title: title,
                    emoji: emoji,
                    completed: completed,
                    total: total
                )
            }
            self.visions = summaries
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadVisionsProgress failed: \(error.localizedDescription)")
#endif
            self.visions = []
        }
    }

    private func normalizedTitle(_ raw: String?, fallback: String) -> String {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? fallback : trimmed
    }

    private func loadMetrics() async {
        // 1) Show cached streak immediately for instant UI
        if let profile = manager.userProfile, let loginStreak = profile.stats.loginStreak {
            self.streakDays = loginStreak
        }
        
        guard let uid = manager.currentUser?.id else {
            self.streakDays = 0
            self.habitsDone = 0
            return
        }

        do {
            // 2) Fetch habits done count
            let response = try await manager.client
                .from("v_habits_in_progress")
                .select("day_key")
                .eq("user_id", value: uid.uuidString.lowercased())
                .eq("completed", value: true)
                .execute()

            struct CompletionRow: Decodable { let day_key: String }
            let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: response.data)
            self.habitsDone = rows.count
            
            // 3) Recalculate streak in background (non-blocking)
            let currentStreak = self.streakDays
            Task { @MainActor [weak self] in
                do {
                    let correctedStreak = try await LoginStreakService.shared.recalculateStreak()
                    if currentStreak != correctedStreak {
                        self?.streakDays = correctedStreak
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

    private func loadPosts() async {
        guard let ownerUUID = UUID(uuidString: userId) ?? manager.currentUser?.id else {
            posts = []
            return
        }

        let models = await fetchUserPostsAsync(userId: ownerUUID)
        let meta = await fetchHabitMeta(for: ownerUUID)

        let mapped: [PostItem] = models.compactMap { m in
            guard let id = m.id else { return nil }
            return PostItem(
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

    private func bindProfileUpdates() {
        manager.$userProfile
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
        let trimmedUsername = profile.username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDisplayName = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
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
            print("⚠️ [ProfileViewModel] fetchHabitMeta failed: \(error.localizedDescription)")
#endif
            return [:]
        }
    }

    func makeEntry(for post: PostItem) -> VisionFeedEntry? {
        let ownerUUID = UUID(uuidString: userId) ?? manager.currentUser?.id ?? post.id
        let user = VisionFeedEntry.User(
            id: ownerUUID,
            username: username,
            displayName: displayName,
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
            id: "\(post.id.uuidString)-profile",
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
    
    // MARK: - Delete Post
    
    func deletePost(_ post: PostItem) async {
        // Create the PostModel from PostItem
        let postModel = SupabaseManager.PostModel(
            id: post.id,
            user_id: UUID(uuidString: userId) ?? manager.currentUser?.id ?? UUID(),
            vision_id: post.visionId,
            image_url_back: post.backURL,
            image_url_front: post.frontURL,
            created_at: post.createdAt,
            vision_capture_id: post.captureId
        )
        
        await withCheckedContinuation { continuation in
            manager.deletePost(postModel) { [weak self] success, error in
                if success {
                    // Remove from local posts array
                    Task { @MainActor in
                        self?.posts.removeAll { $0.id == post.id }
                    }
                } else {
                    #if DEBUG
                    print("❌ [ProfileViewModel] deletePost failed: \(error ?? "unknown error")")
                    #endif
                }
                continuation.resume()
            }
        }
    }
    
    // MARK: - Setup Groups
    
    private func loadSetupGroups() async {
        guard let uid = manager.currentUser?.id else {
            self.setupGroups = []
            return
        }
        
        do {
            let client = manager.client
            let userIdString = uid.uuidString.lowercased()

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
#if DEBUG
            print("⚠️ [ProfileViewModel] loadSetupGroups failed: \(error.localizedDescription)")
#endif
            self.setupGroups = []
        }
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
    
    // MARK: - Percentile Rank
    
    private func loadPercentileRank() async {
        guard let uid = manager.currentUser?.id else {
            self.percentileRank = nil
            return
        }
        
        do {
            // Call the RPC function to get percentile (uses caching)
            let response = try await manager.client
                .rpc("get_user_percentile", params: ["p_user_id": uid.uuidString.lowercased()])
                .execute()
            
            struct PercentileResponse: Decodable {
                let percentileRank: Int?
                
                enum CodingKeys: String, CodingKey {
                    case percentileRank = "percentileRank"
                }
            }
            
            let result = try JSONDecoder().decode(PercentileResponse.self, from: response.data)
            
            if let rawRank = result.percentileRank {
                self.percentileRank = Self.bucketPercentile(rawRank)
            } else {
                self.percentileRank = nil
            }
        } catch {
            #if DEBUG
            print("⚠️ [ProfileViewModel] loadPercentileRank failed: \(error.localizedDescription)")
            #endif
            // Fallback to cached value from profile stats if available
            if let rawRank = manager.userProfile?.stats.percentileRank {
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



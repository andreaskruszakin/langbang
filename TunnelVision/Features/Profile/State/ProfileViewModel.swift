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
    private let habitRepository: HabitRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol
    private let edgeRepository: EdgeRepositoryProtocol
    private let loginStreakService: AuthLoginStreakService
    private var cancellables: Set<AnyCancellable> = []

    init(
        dependencies: AppDependencies,
        habitRepository: HabitRepositoryProtocol? = nil,
        visionRepository: VisionRepositoryProtocol? = nil,
        edgeRepository: EdgeRepositoryProtocol? = nil
    ) {
        let deps = dependencies
        self.authStore = deps.authStore
        self.profileService = deps.profileService
        self.habitRepository = habitRepository ?? deps.repositoryRegistry.habitRepository
        self.visionRepository = visionRepository ?? deps.repositoryRegistry.visionRepository
        self.edgeRepository = edgeRepository ?? deps.repositoryRegistry.edgeRepository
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
            async let groupsTask: [VisionGroup] = self.visionRepository.fetchVisionGroups(userId: uid)
            async let habitsTask = self.habitRepository.fetchHabits(userId: uid)
            async let occsTask = self.habitRepository.fetchHabitOccurrences(userId: uid, fromDayKey: todayKey, toDayKey: todayKey)

            let (groups, habits, occs) = try await (groupsTask, habitsTask, occsTask)

            var habitCounts: [UUID: Int] = [:]
            var habitGroupMap: [UUID: UUID] = [:]
            for habit in habits {
                if let groupId = habit.visionGroupId {
                    habitCounts[groupId, default: 0] += 1
                    habitGroupMap[habit.id] = groupId
                }
            }

            var completedCounts: [UUID: Int] = [:]
            for occ in occs {
                if let progress = occ.progress, progress.completed {
                    if let group = habitGroupMap[occ.habitId] {
                        completedCounts[group, default: 0] += 1
                    }
                }
            }

            let summaries: [VisionSummary] = groups.compactMap { group in
                let title = group.name.orDefault("Vision")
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
            let dayKeys = try await self.habitRepository.fetchHabitCompletions(userId: uid, upToDayKey: nil).map(\.dayKey)
            self.habitsDone = dayKeys.count
            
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
            async let groupsTask = self.visionRepository.fetchVisionGroups(userId: uid)
            async let habitsTask = self.habitRepository.fetchHabits(userId: uid)

            let (groups, habits) = try await (groupsTask, habitsTask)

            let groupsById = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) })
            var groupedItems: [UUID: [SetupItem]] = [:]
            var ungrouped: [SetupItem] = []

            for habit in habits {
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

            let result: [SetupGroup] = groups.map { group in
                SetupGroup(
                    id: group.id,
                    title: group.name.orDefault("Vision"),
                    emoji: group.emoji,
                    items: groupedItems[group.id] ?? []
                )
            }.filter { !$0.items.isEmpty }

            self.setupGroups = result
        } catch {
#if DEBUG
            print("⚠️ [ProfileViewModel] loadSetupGroups failed: \(error.localizedDescription)")
#endif
            self.setupGroups = []
        }
    }

    private func makeSubtitle(habit: Habit) -> String {
        let dayPrefix = daySummary(habit: habit)
        switch habit.habitType {
        case .schedule:
            if let schedule = habit.schedule { 
                return "\(dayPrefix), \(schedule.fromTime.asString.hourMinute) – \(schedule.toTime.asString.hourMinute)" 
            }
            return dayPrefix
        case .track:
            if let goal = habit.trackGoal { return "\(dayPrefix), \(goal.goalValue) \(goal.goalUnit.orDefault("units"))" }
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
            return "None"
        }
    }

    // Note: hm() moved to String.hourMinute extension in Core/Utils/String+Extensions.swift
    // Note: unitLabel() replaced with String?.orDefault("units") extension
    
    // MARK: - Percentile Rank
    
    private func loadPercentileRank() async {
        guard let uid = authStore.currentUser?.id else {
            self.percentileRank = nil
            return
        }
        
        do {
            if let rawRank = try await self.edgeRepository.fetchPercentileRank(userId: uid) {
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

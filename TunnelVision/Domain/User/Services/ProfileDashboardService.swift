import Foundation

final class ProfileDashboardService: ProfileDashboardServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let visionRepository: VisionRepositoryProtocol
    private let edgeRepository: EdgeRepositoryProtocol

    init(
        habitRepository: HabitRepositoryProtocol,
        visionRepository: VisionRepositoryProtocol,
        edgeRepository: EdgeRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.visionRepository = visionRepository
        self.edgeRepository = edgeRepository
    }

    func fetchVisionSummaries(userId: UUID, dayKey: String) async throws -> [VisionSummary] {
        async let groupsTask: [VisionGroup] = visionRepository.fetchVisionGroups(userId: userId)
        async let habitsTask = habitRepository.fetchHabits(userId: userId)
        async let occsTask = habitRepository.fetchHabitOccurrences(userId: userId, fromDayKey: dayKey, toDayKey: dayKey)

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

        return groups.compactMap { group in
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
    }

    func fetchSetupGroups(userId: UUID) async throws -> [ProfileSetupGroup] {
        async let groupsTask = visionRepository.fetchVisionGroups(userId: userId)
        async let habitsTask = habitRepository.fetchHabits(userId: userId)

        let (groups, habits) = try await (groupsTask, habitsTask)

        var seenGroupIds = Set<UUID>()
        let orderedGroups = groups.filter { seenGroupIds.insert($0.id).inserted }
        let groupsById = Dictionary(orderedGroups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var groupedItems: [UUID: [ProfileSetupItem]] = [:]
        var ungrouped: [ProfileSetupItem] = []
        var seenHabitIds = Set<UUID>()

        for habit in habits {
            guard seenHabitIds.insert(habit.id).inserted else { continue }
            let subtitle = makeSubtitleProfile(habit: habit)
            let item = ProfileSetupItem(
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

        var result: [ProfileSetupGroup] = orderedGroups.map { group in
            ProfileSetupGroup(
                id: group.id,
                title: group.name.orDefault("Vision"),
                emoji: group.emoji,
                items: groupedItems[group.id] ?? []
            )
        }.filter { !$0.items.isEmpty }

        if !ungrouped.isEmpty {
            result.append(
                ProfileSetupGroup(
                    id: UUID(),
                    title: "My habits",
                    emoji: nil,
                    items: ungrouped
                )
            )
        }

        return result
    }

    func fetchPublicSetupGroups(userId: UUID, viewerId: UUID?) async throws -> [ProfileSetupGroup] {
        async let groupsTask = visionRepository.fetchVisionGroups(userId: userId)
        async let habitsTask = habitRepository.fetchHabits(userId: userId)

        let (groups, habits) = try await (groupsTask, habitsTask)

        let visibleHabits = habits.filter { h in
            if let viewerId, h.userId == viewerId { return true }
            return h.visibility == .public
        }

        var seenGroupIds = Set<UUID>()
        let orderedGroups = groups.filter { seenGroupIds.insert($0.id).inserted }
        let groupsById = Dictionary(orderedGroups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var groupedItems: [UUID: [ProfileSetupItem]] = [:]
        var ungrouped: [ProfileSetupItem] = []
        var seenHabitIds = Set<UUID>()

        for habit in visibleHabits {
            guard seenHabitIds.insert(habit.id).inserted else { continue }
            let subtitle = makeSubtitlePublic(habit: habit)
            let item = ProfileSetupItem(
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

        var result: [ProfileSetupGroup] = orderedGroups.map { group in
            ProfileSetupGroup(
                id: group.id,
                title: group.name.orDefault("Vision"),
                emoji: group.emoji,
                items: groupedItems[group.id] ?? []
            )
        }.filter { !$0.items.isEmpty }

        if !ungrouped.isEmpty {
            result.append(
                ProfileSetupGroup(
                    id: UUID(),
                    title: "Other",
                    emoji: nil,
                    items: ungrouped
                )
            )
        }

        return result
    }

    func fetchHabitCompletionCount(userId: UUID) async throws -> Int {
        let keys = try await habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: nil).map(\.dayKey)
        return keys.count
    }

    func fetchPublicHabitCompletionCount(userId: UUID) async throws -> Int {
        let endKey = DomainDateUtils.dayKey(for: Date.now)
        let rows = try await habitRepository.fetchWeeklyHabitProgress(
            userIds: [userId],
            startKey: "1970-01-01",
            endKey: endKey
        )
        return rows.count
    }

    func fetchPercentileRank(userId: UUID) async throws -> Int? {
        try await edgeRepository.fetchPercentileRank(userId: userId)
    }

    func fetchHabit(id: UUID) async throws -> Habit {
        try await habitRepository.fetchHabit(id: id)
    }

    // MARK: - Formatting Helpers

    private func makeSubtitleProfile(habit: Habit) -> String {
        let dayPrefix = daySummaryProfile(habit: habit)
        switch habit.habitType {
        case .schedule:
            if let schedule = habit.schedule {
                let timeRange = "\(schedule.fromTime.asString.hourMinute) – \(schedule.toTime.asString.hourMinute)"
                return dayPrefix.isEmpty ? timeRange : "\(dayPrefix), \(timeRange)"
            }
            return dayPrefix
        case .track:
            return dayPrefix
        case .timer:
            return dayPrefix
        }
    }

    private func daySummaryProfile(habit: Habit) -> String {
        let days = habit.recurrence.days
        if let target = habit.recurrence.timesPerWeekTarget, target > 0 {
            return "\(target)x/week"
        }
        if !days.isEmpty {
            return HabitRecurrenceFormatter.label(for: days, placeholder: "")
        }
        switch habit.recurrence.frequency {
        case .daily:
            return "Daily"
        case .weekdays:
            return "Weekdays"
        case .weekends:
            return "Weekends"
        case .weekly:
            return "Weekly"
        case .custom:
            return "Custom"
        case .none:
            return ""
        }
    }

    private func makeSubtitlePublic(habit: Habit) -> String {
        let dayPrefix = daySummaryPublic(habit: habit)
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
            if let timer = habit.timer { return "\(dayPrefix), \(HabitTimeFormatter.prettyHM(timer.durationSeconds))" }
            return dayPrefix
        }
    }

    private func daySummaryPublic(habit: Habit) -> String {
        if let target = habit.recurrence.timesPerWeekTarget, target > 0 {
            return "\(target)x/week"
        }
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
}

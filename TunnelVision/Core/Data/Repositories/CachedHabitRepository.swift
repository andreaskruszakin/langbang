import Foundation

final class CachedHabitRepository: HabitRepositoryProtocol {
    private let remote: HabitRepositoryProtocol
    private let detailStore: CacheStore<Habit>
    private let listStore: CacheStore<[Habit]>
    private let detailPolicy: CachePolicy
    private let listPolicy: CachePolicy
    private let logger: CacheEventLogging?

    init(
        remote: HabitRepositoryProtocol,
        detailStore: CacheStore<Habit> = CacheStore(namespace: "habit-detail-cache"),
        listStore: CacheStore<[Habit]> = CacheStore(namespace: "habit-list-cache"),
        detailPolicy: CachePolicy = CacheConfiguration.habitDetail,
        listPolicy: CachePolicy = CacheConfiguration.habitList,
        logger: CacheEventLogging? = CachePrintLogger()
    ) {
        self.remote = remote
        self.detailStore = detailStore
        self.listStore = listStore
        self.detailPolicy = detailPolicy
        self.listPolicy = listPolicy
        self.logger = logger
    }

    // MARK: - Standard Habit CRUD

    func fetchHabit(id: UUID) async throws -> Habit {
        let key = detailKey(for: id)
        switch detailStore.get(key, policy: detailPolicy) {
        case .hit(let habit):
            log(.hit, operation: "fetchHabit", key: key, namespace: detailStore.cacheIdentifier)
            return annotate(habit, isFromCache: true, isStale: false)
        case .stale(let habit):
            log(.stale, operation: "fetchHabit", key: key, namespace: detailStore.cacheIdentifier)
            Task { [weak self] in
                guard let self else { return }
                _ = try? await self.refreshHabit(id: id)
            }
            return annotate(habit, isFromCache: true, isStale: true)
        case .miss:
            log(.miss, operation: "fetchHabit", key: key, namespace: detailStore.cacheIdentifier)
            return try await refreshHabit(id: id)
        }
    }

    func fetchHabits(ids: [UUID]) async throws -> [Habit] {
        let habits = try await remote.fetchHabits(ids: ids)
        cacheHabitDetails(habits)
        return habits
    }

    func fetchHabits(userId: UUID) async throws -> [Habit] {
        let key = listKey(for: userId)
        switch listStore.get(key, policy: listPolicy) {
        case .hit(let habits):
            log(.hit, operation: "fetchHabits", key: key, namespace: listStore.cacheIdentifier)
            return annotate(habits, isFromCache: true, isStale: false)
        case .stale(let habits):
            log(.stale, operation: "fetchHabits", key: key, namespace: listStore.cacheIdentifier)
            Task { [weak self] in
                guard let self else { return }
                _ = try? await self.refreshHabits(userId: userId)
            }
            return annotate(habits, isFromCache: true, isStale: true)
        case .miss:
            log(.miss, operation: "fetchHabits", key: key, namespace: listStore.cacheIdentifier)
            return try await refreshHabits(userId: userId)
        }
    }

    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit {
        if forceRefresh {
            log(.refresh, operation: "fetchHabit", key: detailKey(for: id), namespace: detailStore.cacheIdentifier)
            return try await refreshHabit(id: id)
        }
        return try await fetchHabit(id: id)
    }

    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] {
        if forceRefresh {
            log(.refresh, operation: "fetchHabits", key: listKey(for: userId), namespace: listStore.cacheIdentifier)
            return try await refreshHabits(userId: userId)
        }
        return try await fetchHabits(userId: userId)
    }

    func createHabit(_ item: Habit) async throws -> Habit {
        let created = try await remote.createHabit(item)
        cacheHabitDetail(created)
        invalidateLists(for: created.userId, habitId: created.id)
        return created
    }

    func deleteHabit(id: UUID) async throws {
        try await remote.deleteHabit(id: id)
        invalidateHabit(id: id)
    }

    // MARK: - Specialized Blocking Query

    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] {
        try await remote.fetchHabitsWithBlocks(userId: userId)
    }

    // MARK: - Standard Habit Occurrence CRUD

    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence {
        try await remote.fetchHabitOccurrence(id: id)
    }

    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] {
        try await remote.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
    }

    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        try await remote.fetchHabitOccurrences(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
    }

    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        try await remote.fetchHabitOccurrences(userId: userId, fromDayKey: fromDayKey, toDayKey: toDayKey)
    }

    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence {
        try await remote.createHabitOccurrence(item)
    }

    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence {
        try await remote.updateHabitOccurrence(item)
    }

    func deleteHabitOccurrence(id: UUID) async throws {
        try await remote.deleteHabitOccurrence(id: id)
    }

    // MARK: - Standard Habit Progress CRUD

    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData {
        try await remote.fetchHabitProgress(id: id)
    }

    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] {
        try await remote.fetchHabitProgress(occurrenceId: occurrenceId)
    }

    func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData {
        try await remote.createHabitProgress(item, occurrenceId: occurrenceId)
    }

    func updateHabitProgress(_ item: HabitOccurrence.ProgressData) async throws -> HabitOccurrence.ProgressData {
        try await remote.updateHabitProgress(item)
    }

    func deleteHabitProgress(id: UUID) async throws {
        try await remote.deleteHabitProgress(id: id)
    }

    func deleteHabitProgress(occurrenceId: UUID) async throws {
        try await remote.deleteHabitProgress(occurrenceId: occurrenceId)
    }

    // MARK: - Standard Habit Block CRUD

    func fetchHabitBlocks(habitId: UUID) async throws -> [HabitBlock] {
        try await remote.fetchHabitBlocks(habitId: habitId)
    }

    func createHabitBlock(_ item: HabitBlock) async throws -> HabitBlock {
        try await remote.createHabitBlock(item)
    }

    func updateHabitBlock(_ item: HabitBlock) async throws -> HabitBlock {
        try await remote.updateHabitBlock(item)
    }

    func deleteHabitBlock(habitId: UUID, itemType: String?) async throws {
        try await remote.deleteHabitBlock(habitId: habitId, itemType: itemType)
    }

    // MARK: - Standard Habit Component CRUD
    // Track Goal
    func fetchHabitTrackGoal(habitId: UUID) async throws -> Habit.TrackGoalData? {
        try await remote.fetchHabitTrackGoal(habitId: habitId)
    }

    func createHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData {
        try await remote.createHabitTrackGoal(item, habitId: habitId)
    }

    func updateHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData {
        try await remote.updateHabitTrackGoal(item, habitId: habitId)
    }

    func deleteHabitTrackGoal(habitId: UUID) async throws {
        try await remote.deleteHabitTrackGoal(habitId: habitId)
    }

    // Schedule
    func fetchHabitSchedule(habitId: UUID) async throws -> Habit.ScheduleData? {
        try await remote.fetchHabitSchedule(habitId: habitId)
    }

    func createHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData {
        try await remote.createHabitSchedule(item, habitId: habitId)
    }

    func updateHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData {
        try await remote.updateHabitSchedule(item, habitId: habitId)
    }

    func deleteHabitSchedule(habitId: UUID) async throws {
        try await remote.deleteHabitSchedule(habitId: habitId)
    }

    // Timer
    func fetchHabitTimer(habitId: UUID) async throws -> Habit.TimerData? {
        try await remote.fetchHabitTimer(habitId: habitId)
    }

    func createHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData {
        try await remote.createHabitTimer(item, habitId: habitId)
    }

    func updateHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData {
        try await remote.updateHabitTimer(item, habitId: habitId)
    }

    func deleteHabitTimer(habitId: UUID) async throws {
        try await remote.deleteHabitTimer(habitId: habitId)
    }

    // Recurrence
    func fetchHabitRecurrence(habitId: UUID) async throws -> Habit.RecurrenceData? {
        try await remote.fetchHabitRecurrence(habitId: habitId)
    }

    func createHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws -> Habit.RecurrenceData {
        try await remote.createHabitRecurrence(item, habitId: habitId)
    }

    func updateHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws {
        try await remote.updateHabitRecurrence(item, habitId: habitId)
    }

    func deleteHabitRecurrence(habitId: UUID) async throws {
        try await remote.deleteHabitRecurrence(habitId: habitId)
    }

    // Reminders
    func fetchHabitReminders(habitId: UUID) async throws -> [Habit.ReminderData] {
        try await remote.fetchHabitReminders(habitId: habitId)
    }

    func createHabitReminder(_ item: Habit.ReminderData, habitId: UUID) async throws -> Habit.ReminderData {
        try await remote.createHabitReminder(item, habitId: habitId)
    }

    func updateHabitReminder(_ item: Habit.ReminderData) async throws -> Habit.ReminderData {
        try await remote.updateHabitReminder(item)
    }

    func deleteHabitReminder(id: UUID) async throws {
        try await remote.deleteHabitReminder(id: id)
    }

    func deleteHabitReminders(habitId: UUID) async throws {
        try await remote.deleteHabitReminders(habitId: habitId)
    }

    // MARK: - Standardized Query Methods (Domain Models)

    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] {
        try await remote.fetchHabitCompletions(userId: userId, upToDayKey: upToDayKey)
    }

    func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] {
        try await remote.fetchHabitCompletions(habitId: habitId)
    }

    func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] {
        try await remote.fetchHabitSkips(habitId: habitId)
    }

    func fetchHabitStats(userId: UUID) async throws -> HabitStats {
        try await remote.fetchHabitStats(userId: userId)
    }

    func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int {
        try await remote.fetchHabitCount(userId: userId, visionGroupId: visionGroupId)
    }

    // MARK: - Specialized Methods (Pillar Verbs Only)

    func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int {
        let updated = try await remote.updateHabits(userId: userId, fromOldVisionId: fromOldVisionId, toNewVisionId: toNewVisionId)
        invalidateUserCaches(userId: userId)
        return updated
    }

    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool) async throws {
        try await remote.updateHabitProgress(habitId: habitId, dayKey: dayKey, value: value, unit: unit, completed: completed)
    }

    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData {
        try await remote.createHabitProgress(occurrenceId: occurrenceId, value: value, unit: unit, completed: completed, completedAt: completedAt)
    }

    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        try await remote.fetchHabitOccurrenceId(habitId: habitId, dayKey: dayKey)
    }

    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        try await remote.createHabitOccurrence(habitId: habitId, dayKey: dayKey)
    }

    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence {
        try await remote.createHabitOccurrence(habitId: habitId, dayKey: dayKey, startAt: startAt)
    }

    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence {
        try await remote.updateHabitOccurrence(id: id, startAt: startAt, endAt: endAt)
    }

    // MARK: - Shared Methods (used by HabitMutationService)

    func insertHabit(payload: [String: AnyCodable]) async throws -> UUID {
        let createdId = try await remote.insertHabit(payload: payload)
        if let userId = userId(from: payload) {
            invalidateLists(for: userId, habitId: createdId)
        } else {
            invalidateHabit(id: createdId)
        }
        return createdId
    }

    func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws {
        try await remote.updateHabit(id: id, payload: payload)
        invalidateHabit(id: id)
    }

    // MARK: - Leaderboard Query

    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitProgressRow] {
        try await remote.fetchWeeklyHabitProgress(userIds: userIds, startKey: startKey, endKey: endKey)
    }

    // MARK: - Private

    private func refreshHabits(userId: UUID) async throws -> [Habit] {
        let start = CFAbsoluteTimeGetCurrent()
        let habits = try await remote.fetchHabits(userId: userId)
        log(
            .refresh,
            operation: "fetchHabits",
            key: listKey(for: userId),
            namespace: listStore.cacheIdentifier,
            duration: CFAbsoluteTimeGetCurrent() - start
        )
        cacheHabitsList(habits, userId: userId)
        cacheHabitDetails(habits)
        return annotate(habits, isFromCache: false, isStale: false)
    }

    private func refreshHabit(id: UUID) async throws -> Habit {
        let start = CFAbsoluteTimeGetCurrent()
        let habit = try await remote.fetchHabit(id: id)
        log(
            .refresh,
            operation: "fetchHabit",
            key: detailKey(for: id),
            namespace: detailStore.cacheIdentifier,
            duration: CFAbsoluteTimeGetCurrent() - start
        )
        cacheHabitDetail(habit)
        return annotate(habit, isFromCache: false, isStale: false)
    }

    private func cacheHabitsList(_ habits: [Habit], userId: UUID) {
        let tags = tagsForHabits(habits, userId: userId)
        let sanitized = habits.map { $0.withoutCacheMetadata() }
        listStore.set(sanitized, for: listKey(for: userId), tags: tags)
    }

    private func cacheHabitDetails(_ habits: [Habit]) {
        for habit in habits {
            cacheHabitDetail(habit)
        }
    }

    private func cacheHabitDetail(_ habit: Habit) {
        let sanitized = habit.withoutCacheMetadata()
        let tags = [habitTag(habit.id), userTag(habit.userId)]
        detailStore.set(sanitized, for: detailKey(for: habit.id), tags: tags)
    }

    private func invalidateLists(for userId: UUID, habitId: UUID) {
        let user = userTag(userId)
        let habit = habitTag(habitId)
        listStore.invalidate(tag: user)
        listStore.invalidate(tag: habit)
        detailStore.invalidate(tag: habit)
        log(.invalidate, operation: "invalidateLists", key: "\(user),\(habit)", namespace: listStore.cacheIdentifier)
    }

    private func invalidateUserCaches(userId: UUID) {
        let user = userTag(userId)
        listStore.invalidate(tag: user)
        detailStore.invalidate(tag: user)
        log(.invalidate, operation: "invalidateUserCaches", key: user, namespace: listStore.cacheIdentifier)
    }

    private func invalidateHabit(id: UUID) {
        let habit = habitTag(id)
        listStore.invalidate(tag: habit)
        detailStore.invalidate(tag: habit)
        log(.invalidate, operation: "invalidateHabit", key: habit, namespace: listStore.cacheIdentifier)
    }

    private func tagsForHabits(_ habits: [Habit], userId: UUID) -> [String] {
        var tags = Set<String>()
        tags.insert(userTag(userId))
        for habit in habits {
            tags.insert(habitTag(habit.id))
        }
        return Array(tags)
    }

    private func userId(from payload: [String: AnyCodable]) -> UUID? {
        guard let value = payload["user_id"]?.value else { return nil }
        if let stringValue = value as? String {
            return UUID(uuidString: stringValue)
        }
        return value as? UUID
    }

    private func listKey(for userId: UUID) -> String {
        "habits_list_\(userId.uuidString.lowercased())"
    }

    private func detailKey(for habitId: UUID) -> String {
        "habit_detail_\(habitId.uuidString.lowercased())"
    }

    private func habitTag(_ habitId: UUID) -> String {
        "habit_\(habitId.uuidString.lowercased())"
    }

    private func userTag(_ userId: UUID) -> String {
        "user_\(userId.uuidString.lowercased())"
    }

    private func annotate(_ habit: Habit, isFromCache: Bool, isStale: Bool) -> Habit {
        var copy = habit
        copy.cacheMetadata = CacheMetadata(isFromCache: isFromCache, isStale: isStale)
        return copy
    }

    private func annotate(_ habits: [Habit], isFromCache: Bool, isStale: Bool) -> [Habit] {
        habits.map { annotate($0, isFromCache: isFromCache, isStale: isStale) }
    }

    private func log(
        _ result: CacheEventResult,
        operation: String,
        key: String,
        namespace: String,
        duration: TimeInterval? = nil
    ) {
        logger?.log(CacheEvent(namespace: namespace, operation: operation, key: key, result: result, duration: duration))
    }
    
    // MARK: - Batch Operations
    
    func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int {
        // Forward to remote - no caching for batch operations
        try await remote.ensureOccurrences(startDate: startDate, endDate: endDate)
    }
}

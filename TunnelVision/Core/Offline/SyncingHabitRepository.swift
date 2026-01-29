import Foundation

/// Local-aware repository that falls back to cached Core Data when network calls fail.
/// Remote results update the local store for offline use.
final class SyncingHabitRepository: HabitRepositoryProtocol {
    private let local: LocalHabitRepository
    private let remote: HabitRepositoryProtocol

    init(
        local: LocalHabitRepository = LocalHabitRepository(),
        remote: HabitRepositoryProtocol
    ) {
        self.local = local
        self.remote = remote
    }

    // MARK: - Standard Habit CRUD

    func fetchHabit(id: UUID) async throws -> Habit {
        do {
            let habit = try await remote.fetchHabit(id: id)
            await local.upsertHabit(habit)
            return habit
        } catch {
            if let cached = await local.fetchHabit(id: id) {
                return annotate(cached, isFromCache: true, isStale: true)
            }
            throw error
        }
    }

    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit {
        if forceRefresh {
            let habit = try await remote.fetchHabit(id: id, forceRefresh: true)
            await local.upsertHabit(habit)
            return habit
        }
        return try await fetchHabit(id: id)
    }

    func fetchHabits(ids: [UUID]) async throws -> [Habit] {
        do {
            let habits = try await remote.fetchHabits(ids: ids)
            await local.upsertHabits(habits)
            return habits
        } catch {
            let cached = await local.fetchHabits(ids: ids)
            guard cached.isEmpty == false else { throw error }
            return annotate(cached, isFromCache: true, isStale: true)
        }
    }

    func fetchHabits(userId: UUID) async throws -> [Habit] {
        do {
            let habits = try await remote.fetchHabits(userId: userId)
            await local.upsertHabits(habits)
            return habits
        } catch {
            let cached = await local.fetchHabits(userId: userId)
            guard cached.isEmpty == false else { throw error }
            return annotate(cached, isFromCache: true, isStale: true)
        }
    }

    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] {
        if forceRefresh {
            let habits = try await remote.fetchHabits(userId: userId, forceRefresh: true)
            await local.upsertHabits(habits)
            return habits
        }
        return try await fetchHabits(userId: userId)
    }

    func createHabit(_ item: Habit) async throws -> Habit {
        let created = try await remote.createHabit(item)
        await local.upsertHabit(created)
        return created
    }

    func deleteHabit(id: UUID) async throws {
        try await remote.deleteHabit(id: id)
        await local.softDeleteHabit(id: id)
    }

    // MARK: - Specialized Blocking Query

    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] {
        try await remote.fetchHabitsWithBlocks(userId: userId)
    }

    // MARK: - Standard Habit Occurrence CRUD

    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence {
        do {
            let occurrence = try await remote.fetchHabitOccurrence(id: id)
            await local.upsertOccurrences([occurrence])
            return occurrence
        } catch {
            if let cached = await local.fetchHabitOccurrence(id: id) {
                return cached
            }
            throw error
        }
    }

    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] {
        do {
            let occurrences = try await remote.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
            await local.upsertOccurrences(occurrences)
            return occurrences
        } catch {
            let cached = await local.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
            guard cached.isEmpty == false else { throw error }
            return cached
        }
    }

    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        do {
            let occurrences = try await remote.fetchHabitOccurrences(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
            await local.upsertOccurrences(occurrences)
            return occurrences
        } catch {
            let cached = await local.fetchHabitOccurrences(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
            guard cached.isEmpty == false else { throw error }
            return cached
        }
    }

    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        do {
            let occurrences = try await remote.fetchHabitOccurrences(userId: userId, fromDayKey: fromDayKey, toDayKey: toDayKey)
            await local.upsertOccurrences(occurrences)
            return occurrences
        } catch {
            let cached = await local.fetchHabitOccurrences(userId: userId, fromDayKey: fromDayKey, toDayKey: toDayKey)
            guard cached.isEmpty == false else { throw error }
            return cached
        }
    }

    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence {
        let created = try await remote.createHabitOccurrence(item)
        await local.upsertOccurrences([created])
        return created
    }

    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence {
        let updated = try await remote.updateHabitOccurrence(item)
        await local.upsertOccurrences([updated])
        return updated
    }

    func deleteHabitOccurrence(id: UUID) async throws {
        try await remote.deleteHabitOccurrence(id: id)
        await local.softDeleteOccurrence(id: id)
    }

    // MARK: - Standard Habit Progress CRUD

    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData {
        do {
            let progress = try await remote.fetchHabitProgress(id: id)
            return progress
        } catch {
            if let cached = await local.fetchHabitProgress(id: id) {
                return cached
            }
            throw error
        }
    }

    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] {
        do {
            let progress = try await remote.fetchHabitProgress(occurrenceId: occurrenceId)
            for entry in progress {
                await local.upsertProgress(entry, occurrenceId: occurrenceId)
            }
            return progress
        } catch {
            let cached = await local.fetchHabitProgress(occurrenceId: occurrenceId)
            guard cached.isEmpty == false else { throw error }
            return cached
        }
    }

    func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData {
        let created = try await remote.createHabitProgress(item, occurrenceId: occurrenceId)
        await local.upsertProgress(created, occurrenceId: occurrenceId)
        return created
    }

    func updateHabitProgress(_ item: HabitOccurrence.ProgressData) async throws -> HabitOccurrence.ProgressData {
        let updated = try await remote.updateHabitProgress(item)
        return updated
    }

    func deleteHabitProgress(id: UUID) async throws {
        try await remote.deleteHabitProgress(id: id)
        await local.deleteProgress(id: id)
    }

    func deleteHabitProgress(occurrenceId: UUID) async throws {
        try await remote.deleteHabitProgress(occurrenceId: occurrenceId)
        await local.deleteProgress(occurrenceId: occurrenceId)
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
        try await remote.updateHabits(userId: userId, fromOldVisionId: fromOldVisionId, toNewVisionId: toNewVisionId)
    }

    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool) async throws {
        try await remote.updateHabitProgress(habitId: habitId, dayKey: dayKey, value: value, unit: unit, completed: completed)
    }

    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData {
        let created = try await remote.createHabitProgress(occurrenceId: occurrenceId, value: value, unit: unit, completed: completed, completedAt: completedAt)
        await local.upsertProgress(created, occurrenceId: occurrenceId)
        return created
    }

    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        do {
            return try await remote.fetchHabitOccurrenceId(habitId: habitId, dayKey: dayKey)
        } catch {
            let cached = await local.fetchHabitOccurrenceId(habitId: habitId, dayKey: dayKey)
            guard cached != nil else { throw error }
            return cached
        }
    }

    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        let created = try await remote.createHabitOccurrence(habitId: habitId, dayKey: dayKey)
        await local.upsertOccurrences([created])
        return created
    }

    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence {
        let created = try await remote.createHabitOccurrence(habitId: habitId, dayKey: dayKey, startAt: startAt)
        await local.upsertOccurrences([created])
        return created
    }

    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence {
        let updated = try await remote.updateHabitOccurrence(id: id, startAt: startAt, endAt: endAt)
        await local.upsertOccurrences([updated])
        return updated
    }

    // MARK: - Batch Operations

    func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int {
        try await remote.ensureOccurrences(startDate: startDate, endDate: endDate)
    }

    // MARK: - Shared Methods (used by HabitMutationService)

    func insertHabit(payload: [String: AnyCodable]) async throws -> UUID {
        try await remote.insertHabit(payload: payload)
    }

    func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws {
        try await remote.updateHabit(id: id, payload: payload)
    }

    // MARK: - Leaderboard Query

    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitProgressRow] {
        try await remote.fetchWeeklyHabitProgress(userIds: userIds, startKey: startKey, endKey: endKey)
    }

    // MARK: - Private

    private func annotate(_ habit: Habit, isFromCache: Bool, isStale: Bool) -> Habit {
        var copy = habit
        copy.cacheMetadata = CacheMetadata(isFromCache: isFromCache, isStale: isStale)
        return copy
    }

    private func annotate(_ habits: [Habit], isFromCache: Bool, isStale: Bool) -> [Habit] {
        habits.map { annotate($0, isFromCache: isFromCache, isStale: isStale) }
    }
}

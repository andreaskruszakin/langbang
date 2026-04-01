import Foundation

/// Local-aware repository that falls back to cached Core Data when network calls fail.
/// Remote results update the local store for offline use.
final class SyncingHabitRepository: HabitRepositoryProtocol {
    private let local: LocalHabitRepository
    private let remote: HabitRepositoryProtocol
    private let outbox: OfflineMutationManager
    private let syncTracker: SyncTracker

    init(
        local: LocalHabitRepository,
        remote: HabitRepositoryProtocol,
        outbox: OfflineMutationManager,
        syncTracker: SyncTracker
    ) {
        self.local = local
        self.remote = remote
        self.outbox = outbox
        self.syncTracker = syncTracker
    }

    // MARK: - Standard Habit CRUD

    func fetchHabit(id: UUID) async throws -> Habit {
        if let cached = await local.fetchHabit(id: id) {
            let syncKey = "habit_\(id.uuidString.lowercased())"
            if await syncTracker.startSync(key: syncKey) {
                Task {
                    do {
                        let fresh = try await remote.fetchHabit(id: id)
                        await local.upsertHabit(fresh)
                        await syncTracker.endSync(key: syncKey, success: true)
                    } catch {
                        await syncTracker.endSync(key: syncKey, success: false)
                    }
                }
            }
            return annotate(cached, isFromCache: true, isStale: true)
        }
        
        let habit = try await remote.fetchHabit(id: id)
        await local.upsertHabit(habit)
        return habit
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
        let cached = await local.fetchHabits(ids: ids)
        if !cached.isEmpty {
            let syncKey = "habits_batch_\(ids.count)" 
            if await syncTracker.startSync(key: syncKey) {
                Task {
                    do {
                        let fresh = try await remote.fetchHabits(ids: ids)
                        await local.upsertHabits(fresh)
                        await syncTracker.endSync(key: syncKey, success: true)
                    } catch {
                        await syncTracker.endSync(key: syncKey, success: false)
                    }
                }
            }
            return annotate(cached, isFromCache: true, isStale: true)
        }
        
        let habits = try await remote.fetchHabits(ids: ids)
        await local.upsertHabits(habits)
        return habits
    }

    func fetchHabits(userId: UUID) async throws -> [Habit] {
        let cached = await local.fetchHabits(userId: userId)
        let syncKey = "habits_list_\(userId.uuidString.lowercased())"

        do {
            let habits = try await remote.fetchHabits(userId: userId)
            await local.upsertHabits(habits)
            await syncTracker.endSync(key: syncKey, success: true)
            return habits
        } catch {
            if !cached.isEmpty {
                return annotate(cached, isFromCache: true, isStale: true)
            }
            throw error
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

    func fetchCachedHabitCount(userId: UUID) async -> Int? {
        let cachedCount = await local.fetchHabitCount(userId: userId)
        if cachedCount > 0 {
            return cachedCount
        }

        let syncKey = "habits_list_\(userId.uuidString.lowercased())"
        if await syncTracker.hasSuccessfulSync(key: syncKey) {
            return 0
        }

        return nil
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
        if let cached = await local.fetchHabitOccurrence(id: id) {
            Task {
                if let fresh = try? await remote.fetchHabitOccurrence(id: id) {
                    await local.upsertOccurrences([fresh])
                }
            }
            return cached
        }
        
        let occurrence = try await remote.fetchHabitOccurrence(id: id)
        await local.upsertOccurrences([occurrence])
        return occurrence
    }

    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] {
        let cached = await local.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
        do {
            let occurrences = try await remote.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey)
            await local.upsertOccurrences(occurrences)
            return occurrences
        } catch {
            if !cached.isEmpty { return cached }
            throw error
        }
    }

    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        let cached = await local.fetchHabitOccurrences(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
        do {
            let occurrences = try await remote.fetchHabitOccurrences(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
            await local.upsertOccurrences(occurrences)
            return occurrences
        } catch {
            if !cached.isEmpty { return cached }
            throw error
        }
    }

    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        let cached = await local.fetchHabitOccurrences(userId: userId, fromDayKey: fromDayKey, toDayKey: toDayKey)
        do {
            let occurrences = try await remote.fetchHabitOccurrences(userId: userId, fromDayKey: fromDayKey, toDayKey: toDayKey)
            await local.upsertOccurrences(occurrences)
            return occurrences
        } catch {
            if !cached.isEmpty { return cached }
            throw error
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
        if let cached = await local.fetchHabitProgress(id: id) {
            Task {
                if let fresh = try? await remote.fetchHabitProgress(id: id) {
                    await local.upsertProgress(fresh, occurrenceId: fresh.id) // occurrenceId is same as progress id in some contexts, but should be verified if local repo needs it
                }
            }
            return cached
        }
        
        let progress = try await remote.fetchHabitProgress(id: id)
        // Note: remote fetch for single progress doesn't easily provide occurrenceId, 
        // but local upsert needs it. Syncing single progress is rare.
        return progress
    }

    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] {
        let cached = await local.fetchHabitProgress(occurrenceId: occurrenceId)
        if !cached.isEmpty {
            Task {
                if let fresh = try? await remote.fetchHabitProgress(occurrenceId: occurrenceId) {
                    for entry in fresh {
                        await local.upsertProgress(entry, occurrenceId: occurrenceId)
                    }
                }
            }
            return cached
        }
        
        let progress = try await remote.fetchHabitProgress(occurrenceId: occurrenceId)
        for entry in progress {
            await local.upsertProgress(entry, occurrenceId: occurrenceId)
        }
        return progress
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

    // MARK: - Buddy Up

    func fetchHabitBuddies(habitIds: [UUID]) async throws -> [UUID: HabitFriend] {
        try await remote.fetchHabitBuddies(habitIds: habitIds)
    }

    func upsertHabitBuddy(habitId: UUID, buddyId: UUID) async throws -> HabitFriend {
        try await remote.upsertHabitBuddy(habitId: habitId, buddyId: buddyId)
    }

    func deleteHabitBuddy(habitId: UUID) async throws {
        try await remote.deleteHabitBuddy(habitId: habitId)
    }

    func createHabitBuddyInvite(habitId: UUID, inviteeUserId: UUID) async throws {
        try await remote.createHabitBuddyInvite(habitId: habitId, inviteeUserId: inviteeUserId)
    }

    func fetchIncomingHabitBuddyInvites(userId: UUID) async throws -> [HabitBuddyInvite] {
        try await remote.fetchIncomingHabitBuddyInvites(userId: userId)
    }

    func acceptHabitBuddyInvite(inviteId: UUID) async throws {
        try await remote.acceptHabitBuddyInvite(inviteId: inviteId)
    }

    func declineHabitBuddyInvite(inviteId: UUID) async throws {
        try await remote.declineHabitBuddyInvite(inviteId: inviteId)
    }

    // MARK: - Specialized Methods (Pillar Verbs Only)

    func createHabit(from draft: HabitDraft, userId: UUID, habitId: UUID) async throws -> UUID {
        try await remote.createHabit(from: draft, userId: userId, habitId: habitId)
    }

    func updateHabit(id: UUID, from draft: HabitDraft) async throws {
        try await remote.updateHabit(id: id, from: draft)
    }

    func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int {
        try await remote.updateHabits(userId: userId, fromOldVisionId: fromOldVisionId, toNewVisionId: toNewVisionId)
    }

    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, isSkipped: Bool) async throws {
        try await remote.updateHabitProgress(
            habitId: habitId,
            dayKey: dayKey,
            value: value,
            unit: unit,
            completed: completed,
            isSkipped: isSkipped
        )

        // Keep local cache in sync to avoid UI snapping back on reload.
        if let occurrenceId = await local.fetchHabitOccurrenceId(habitId: habitId, dayKey: dayKey) {
            let existing = await local.fetchHabitProgress(occurrenceId: occurrenceId).first
            let now = Date.now
            let progressUnit = ProgressUnit(rawValue: unit) ?? .reps
            let progress = HabitOccurrence.ProgressData(
                id: existing?.id ?? UUID(),
                value: value,
                unit: progressUnit,
                completed: completed,
                completedAt: completed ? now : nil,
                isSkipped: isSkipped,
                updatedAt: now
            )
            await local.upsertProgress(progress, occurrenceId: occurrenceId)
        }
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
            guard cached != nil else { throw error.asDomainError }
            return cached
        }
    }

    func getOrCreateOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        if let cached = await local.fetchHabitOccurrences(habitId: habitId, dayKey: dayKey).first {
            do {
                let fresh = try await remote.getOrCreateOccurrence(habitId: habitId, dayKey: dayKey)
                await local.upsertOccurrences([fresh])
                return fresh
            } catch {
                if isNetworkError(error) {
                    return cached
                }
                throw error
            }
        }
        let created = try await remote.getOrCreateOccurrence(habitId: habitId, dayKey: dayKey)
        await local.upsertOccurrences([created])
        return created
    }

    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        return try await getOrCreateOccurrence(habitId: habitId, dayKey: dayKey)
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

    // MARK: - Offline Handling

    /// Flushes any pending habit mutations from the outbox.
    public func flushPendingMutations() async {
        let pending = await outbox.fetchPending()
        guard !pending.isEmpty else { return }

        for mutation in pending {
            do {
                switch mutation.type {
                case "createHabitOccurrence":
                    if let payload = try? decode(mutation.payloadJSON, as: [String: String].self),
                       let habitId = mutation.entityId,
                       let dayKey = payload["dayKey"] {
                        _ = try await remote.createHabitOccurrence(habitId: habitId, dayKey: dayKey)
                    }
                case "updateHabitProgress":
                    if let payload = try? decode(mutation.payloadJSON, as: ProgressPayload.self),
                       let habitId = mutation.entityId {
                        try await remote.updateHabitProgress(
                            habitId: habitId,
                            dayKey: payload.dayKey,
                            value: payload.value,
                            unit: payload.unit,
                            completed: payload.completed,
                            isSkipped: payload.isSkipped
                        )
                    }
                case "startHabit":
                    if let payload = try? decode(mutation.payloadJSON, as: StartPayload.self),
                       let habitId = mutation.entityId {
                        _ = try await remote.createHabitOccurrence(habitId: habitId, dayKey: payload.dayKey, startAt: payload.startAt)
                    }
                default:
                    #if DEBUG
                    print("⚠️ [SyncingHabitRepository] Unhandled mutation type: \(mutation.type)")
                    #endif
                }
                outbox.markCompleted(id: mutation.id)
            } catch {
                if !isNetworkError(error) {
                    outbox.markFailed(id: mutation.id, error: error.localizedDescription)
                }
            }
        }
    }

    private func isNetworkError(_ error: Error) -> Bool {
        let nsError = error as NSError
        let networkCodes = [
            NSURLErrorNotConnectedToInternet,
            NSURLErrorNetworkConnectionLost,
            NSURLErrorTimedOut,
            NSURLErrorCannotConnectToHost,
            NSURLErrorDataNotAllowed
        ]
        return networkCodes.contains(nsError.code) || nsError.domain == NSURLErrorDomain
    }

    private func decode<T: Decodable>(_ data: Data?, as type: T.Type) throws -> T {
        guard let data = data else { throw NSError(domain: "SyncingHabitRepository", code: -1) }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(T.self, from: data)
    }

    private struct ProgressPayload: Codable {
        let dayKey: String
        let value: Double
        let unit: String
        let completed: Bool
        let isSkipped: Bool

        init(dayKey: String, value: Double, unit: String, completed: Bool, isSkipped: Bool = false) {
            self.dayKey = dayKey
            self.value = value
            self.unit = unit
            self.completed = completed
            self.isSkipped = isSkipped
        }
    }

    private struct StartPayload: Codable {
        let dayKey: String
        let startAt: Date
    }

    // MARK: - Leaderboard Query

    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress] {
        try await remote.fetchWeeklyHabitProgress(userIds: userIds, startKey: startKey, endKey: endKey)
    }

    func fetchHabitBuddyProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyProgress] {
        try await remote.fetchHabitBuddyProgress(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
    }

    func fetchHabitBuddyDayProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyDayProgress] {
        try await remote.fetchHabitBuddyDayProgress(habitId: habitId, fromDayKey: fromDayKey, toDayKey: toDayKey)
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

import Foundation

/// The habit "server" in demo mode: every habit, occurrence and progress row lives in memory.
///
/// `RepositoryRegistry` hands this to `SyncingHabitRepository` in place of `RemoteHabitRepository`,
/// so the app's own sync and cache code runs unchanged against it. Completing, skipping, creating
/// and deleting habits all work, and nothing is written anywhere a real account could see.
/// State is rebuilt from `DemoSeed` on every launch.
actor DemoHabitBackend: HabitRepositoryProtocol {
    private var habits: [UUID: Habit] = [:]
    private var occurrences: [UUID: HabitOccurrence] = [:]
    private var blocks: [UUID: [HabitBlock]] = [:]

    init(habits: [Habit], occurrences: [HabitOccurrence]) {
        self.habits = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0) })
        self.occurrences = Dictionary(uniqueKeysWithValues: occurrences.map { ($0.id, $0) })
    }

    // MARK: - Habits

    /// Swaps every habit for the ones a first run just made. Their history starts empty.
    func replaceHabits(_ new: [Habit]) {
        habits = Dictionary(uniqueKeysWithValues: new.map { ($0.id, $0) })
        occurrences = [:]
        blocks = [:]
    }

    func fetchHabit(id: UUID) async throws -> Habit {
        guard let habit = habits[id] else { throw DomainError.notFound }
        return habit
    }

    func fetchHabits(ids: [UUID]) async throws -> [Habit] {
        ids.compactMap { habits[$0] }
    }

    func fetchHabits(userId: UUID) async throws -> [Habit] {
        habits.values.filter { $0.userId == userId }.sorted { $0.createdAt < $1.createdAt }
    }

    func createHabit(_ item: Habit) async throws -> Habit {
        habits[item.id] = item
        return item
    }

    func deleteHabit(id: UUID) async throws {
        habits[id] = nil
        blocks[id] = nil
        occurrences = occurrences.filter { $0.value.habitId != id }
    }

    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] {
        try await fetchHabits(userId: userId).map { ($0, blocks[$0.id] ?? []) }
    }

    func createHabit(from draft: HabitDraft, userId: UUID, habitId: UUID) async throws -> UUID {
        let now = Date.now
        habits[habitId] = Habit(
            id: habitId,
            userId: userId,
            title: draft.name,
            emoji: draft.emoji ?? HabitDraft.defaultEmoji,
            habitType: draft.type,
            timezone: draft.timezone ?? TimeZone.current.identifier,
            visibility: .private,
            visionGroupId: draft.visionId,
            createdAt: now,
            updatedAt: now,
            schedule: nil,
            timer: nil,
            trackGoal: nil,
            recurrence: Self.recurrence(from: draft),
            reminders: []
        )
        return habitId
    }

    func updateHabit(id: UUID, from draft: HabitDraft) async throws {
        try change(id) { habit in
            Self.copy(
                habit,
                title: draft.name,
                emoji: draft.emoji ?? HabitDraft.defaultEmoji,
                habitType: draft.type,
                visionGroupId: .some(draft.visionId),
                recurrence: Self.recurrence(from: draft)
            )
        }
    }

    func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int {
        let moved = habits.values.filter { $0.userId == userId && $0.visionGroupId == fromOldVisionId }
        for habit in moved {
            habits[habit.id] = Self.copy(habit, visionGroupId: .some(toNewVisionId))
        }
        return moved.count
    }

    func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int {
        habits.values.filter { $0.userId == userId && $0.visionGroupId == visionGroupId }.count
    }

    // MARK: - Occurrences

    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence {
        guard let occurrence = occurrences[id] else { throw DomainError.notFound }
        return occurrence
    }

    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] {
        occurrences.values.filter { $0.habitId == habitId && $0.dayKey == dayKey }
    }

    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        occurrences.values
            .filter { $0.habitId == habitId && $0.dayKey >= fromDayKey && $0.dayKey <= toDayKey }
            .sorted { $0.dayKey < $1.dayKey }
    }

    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        let mine = Set(habits.values.filter { $0.userId == userId }.map(\.id))
        return occurrences.values
            .filter { mine.contains($0.habitId) && $0.dayKey >= fromDayKey && $0.dayKey <= toDayKey }
            .sorted { $0.dayKey < $1.dayKey }
    }

    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence {
        occurrences[item.id] = item
        return item
    }

    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence {
        // Timing updates arrive with whatever progress the caller last saw; keep the stored one.
        let stored = Self.copy(item, progress: .some(occurrences[item.id]?.progress ?? item.progress))
        occurrences[item.id] = stored
        return stored
    }

    func deleteHabitOccurrence(id: UUID) async throws {
        occurrences[id] = nil
    }

    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? {
        occurrence(habitId: habitId, dayKey: dayKey)?.id
    }

    func getOrCreateOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        if let existing = occurrence(habitId: habitId, dayKey: dayKey) { return existing }
        return try await createHabitOccurrence(habitId: habitId, dayKey: dayKey, startAt: nil)
    }

    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence {
        try await createHabitOccurrence(habitId: habitId, dayKey: dayKey, startAt: nil)
    }

    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence {
        let created = HabitOccurrence(
            id: UUID(), habitId: habitId, dayKey: dayKey,
            startAt: startAt, endAt: nil, updatedAt: .now, progress: nil
        )
        occurrences[created.id] = created
        return created
    }

    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence {
        guard let existing = occurrences[id] else { throw DomainError.notFound }
        let updated = HabitOccurrence(
            id: existing.id, habitId: existing.habitId, dayKey: existing.dayKey,
            startAt: startAt, endAt: endAt, updatedAt: .now, progress: existing.progress
        )
        occurrences[id] = updated
        return updated
    }

    /// The real backend fills in a row per habit per day. The dashboard already builds today's
    /// rows from the habit list when none exist, so the demo creates them only when one is used.
    func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int { 0 }

    // MARK: - Progress

    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData {
        guard let progress = occurrences.values.compactMap(\.progress).first(where: { $0.id == id }) else {
            throw DomainError.notFound
        }
        return progress
    }

    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] {
        occurrences[occurrenceId]?.progress.map { [$0] } ?? []
    }

    func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData {
        try setProgress(item, occurrenceId: occurrenceId)
        return item
    }

    func updateHabitProgress(_ item: HabitOccurrence.ProgressData) async throws -> HabitOccurrence.ProgressData {
        guard let owner = occurrences.values.first(where: { $0.progress?.id == item.id }) else {
            throw DomainError.notFound
        }
        try setProgress(item, occurrenceId: owner.id)
        return item
    }

    func deleteHabitProgress(id: UUID) async throws {
        guard let owner = occurrences.values.first(where: { $0.progress?.id == id }) else { return }
        try setProgress(nil, occurrenceId: owner.id)
    }

    func deleteHabitProgress(occurrenceId: UUID) async throws {
        guard occurrences[occurrenceId] != nil else { return }
        try setProgress(nil, occurrenceId: occurrenceId)
    }

    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, isSkipped: Bool) async throws {
        let target = try await getOrCreateOccurrence(habitId: habitId, dayKey: dayKey)
        let now = Date.now
        let progress = HabitOccurrence.ProgressData(
            id: target.progress?.id ?? UUID(),
            value: value,
            unit: ProgressUnit(rawValue: unit) ?? .reps,
            completed: completed,
            completedAt: completed ? now : nil,
            isSkipped: isSkipped,
            updatedAt: now
        )
        try setProgress(progress, occurrenceId: target.id)
    }

    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData {
        let now = Date.now
        let progress = HabitOccurrence.ProgressData(
            id: UUID(),
            value: value,
            unit: ProgressUnit(rawValue: unit) ?? .reps,
            completed: completed,
            completedAt: completed ? now : nil,
            isSkipped: false,
            updatedAt: now
        )
        try setProgress(progress, occurrenceId: occurrenceId)
        return progress
    }

    // MARK: - Blocks

    func fetchHabitBlocks(habitId: UUID) async throws -> [HabitBlock] {
        blocks[habitId] ?? []
    }

    func createHabitBlock(_ item: HabitBlock) async throws -> HabitBlock {
        blocks[item.habitId, default: []].append(item)
        return item
    }

    func updateHabitBlock(_ item: HabitBlock) async throws -> HabitBlock {
        blocks[item.habitId] = (blocks[item.habitId] ?? []).filter { $0.id != item.id } + [item]
        return item
    }

    func deleteHabitBlock(habitId: UUID, itemType: String?) async throws {
        guard let itemType else { blocks[habitId] = nil; return }
        blocks[habitId] = (blocks[habitId] ?? []).filter { $0.itemType != itemType }
    }

    // MARK: - Habit parts

    func fetchHabitTrackGoal(habitId: UUID) async throws -> Habit.TrackGoalData? { habits[habitId]?.trackGoal }

    func createHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData {
        try change(habitId) { Self.copy($0, trackGoal: .some(item)) }
        return item
    }

    func updateHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData {
        try await createHabitTrackGoal(item, habitId: habitId)
    }

    func deleteHabitTrackGoal(habitId: UUID) async throws {
        try change(habitId) { Self.copy($0, trackGoal: .some(nil)) }
    }

    func fetchHabitSchedule(habitId: UUID) async throws -> Habit.ScheduleData? { habits[habitId]?.schedule }

    func createHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData {
        try change(habitId) { Self.copy($0, schedule: .some(item)) }
        return item
    }

    func updateHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData {
        try await createHabitSchedule(item, habitId: habitId)
    }

    func deleteHabitSchedule(habitId: UUID) async throws {
        try change(habitId) { Self.copy($0, schedule: .some(nil)) }
    }

    func fetchHabitTimer(habitId: UUID) async throws -> Habit.TimerData? { habits[habitId]?.timer }

    func createHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData {
        try change(habitId) { Self.copy($0, timer: .some(item)) }
        return item
    }

    func updateHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData {
        try await createHabitTimer(item, habitId: habitId)
    }

    func deleteHabitTimer(habitId: UUID) async throws {
        try change(habitId) { Self.copy($0, timer: .some(nil)) }
    }

    func fetchHabitRecurrence(habitId: UUID) async throws -> Habit.RecurrenceData? { habits[habitId]?.recurrence }

    func createHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws -> Habit.RecurrenceData {
        try change(habitId) { Self.copy($0, recurrence: item) }
        return item
    }

    func updateHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws {
        try change(habitId) { Self.copy($0, recurrence: item) }
    }

    func deleteHabitRecurrence(habitId: UUID) async throws {
        try change(habitId) { Self.copy($0, recurrence: .empty) }
    }

    func fetchHabitReminders(habitId: UUID) async throws -> [Habit.ReminderData] { habits[habitId]?.reminders ?? [] }

    func createHabitReminder(_ item: Habit.ReminderData, habitId: UUID) async throws -> Habit.ReminderData {
        try change(habitId) { Self.copy($0, reminders: $0.reminders.filter { $0.id != item.id } + [item]) }
        return item
    }

    func updateHabitReminder(_ item: Habit.ReminderData) async throws -> Habit.ReminderData {
        guard let owner = habits.values.first(where: { $0.reminders.contains { $0.id == item.id } }) else {
            throw DomainError.notFound
        }
        return try await createHabitReminder(item, habitId: owner.id)
    }

    func deleteHabitReminder(id: UUID) async throws {
        guard let owner = habits.values.first(where: { $0.reminders.contains { $0.id == id } }) else { return }
        try change(owner.id) { Self.copy($0, reminders: $0.reminders.filter { $0.id != id }) }
    }

    func deleteHabitReminders(habitId: UUID) async throws {
        try change(habitId) { Self.copy($0, reminders: []) }
    }

    // MARK: - History

    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] {
        let mine = Set(habits.values.filter { $0.userId == userId }.map(\.id))
        return occurrences.values
            .filter { mine.contains($0.habitId) && $0.progress?.completed == true }
            .filter { upToDayKey == nil || $0.dayKey <= upToDayKey! }
            .map { HabitCompletion(dayKey: $0.dayKey) }
    }

    func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] {
        occurrences.values
            .filter { $0.habitId == habitId && $0.progress?.completed == true }
            .map { HabitCompletion(dayKey: $0.dayKey) }
    }

    func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] {
        occurrences.values
            .filter { $0.habitId == habitId && $0.progress?.isSkipped == true }
            .map { HabitSkip(dayKey: $0.dayKey) }
    }

    func fetchHabitStats(userId: UUID) async throws -> HabitStats {
        let today = DomainDateUtils.dayKey(for: .now)
        let done = try await fetchHabitCompletions(userId: userId, upToDayKey: nil).filter { $0.dayKey == today }
        return HabitStats(habitsDoneToday: done.count)
    }

    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress] {
        occurrences.values.compactMap { occurrence in
            guard occurrence.progress?.completed == true,
                  occurrence.dayKey >= startKey, occurrence.dayKey <= endKey,
                  let owner = habits[occurrence.habitId]?.userId, userIds.contains(owner) else { return nil }
            return HabitWeeklyProgress(userId: owner, habitId: occurrence.habitId, dayKey: occurrence.dayKey)
        }
    }

    // MARK: - Buddies (the demo user has none)

    func acceptHabitBuddyInvite(inviteId: UUID) async throws {}
    func declineHabitBuddyInvite(inviteId: UUID) async throws {}
    func fetchHabitBuddyDayProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyDayProgress] { [] }
    func fetchHabitBuddyProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyProgress] { [] }

    // MARK: - Helpers

    private func occurrence(habitId: UUID, dayKey: String) -> HabitOccurrence? {
        occurrences.values.first { $0.habitId == habitId && $0.dayKey == dayKey }
    }

    private func change(_ id: UUID, _ transform: (Habit) -> Habit) throws {
        guard let habit = habits[id] else { throw DomainError.notFound }
        habits[id] = transform(habit)
    }

    private func setProgress(_ progress: HabitOccurrence.ProgressData?, occurrenceId: UUID) throws {
        guard let existing = occurrences[occurrenceId] else { throw DomainError.notFound }
        occurrences[occurrenceId] = Self.copy(existing, progress: .some(progress))
    }

    private static func recurrence(from draft: HabitDraft) -> Habit.RecurrenceData {
        let days = draft.selectedDays
        let frequency: FrequencyType
        if let target = draft.frequencyPerWeekTarget, target > 0 {
            frequency = .weekly
        } else if days.isEmpty {
            frequency = .none
        } else if days.count == 7 {
            frequency = .daily
        } else if days == [1, 2, 3, 4, 5] {
            frequency = .weekdays
        } else if days == [6, 7] {
            frequency = .weekends
        } else {
            frequency = days.count == 1 ? .weekly : .custom
        }
        return Habit.RecurrenceData(frequency: frequency, days: days, timesPerWeekTarget: draft.frequencyPerWeekTarget)
    }

    /// `Habit` is immutable, so a change is a copy. The double optionals let a caller clear a part
    /// (`.some(nil)`) or leave it alone (`nil`).
    private static func copy(
        _ habit: Habit,
        title: String? = nil,
        emoji: String? = nil,
        habitType: HabitType? = nil,
        visionGroupId: UUID?? = nil,
        schedule: Habit.ScheduleData?? = nil,
        timer: Habit.TimerData?? = nil,
        trackGoal: Habit.TrackGoalData?? = nil,
        recurrence: Habit.RecurrenceData? = nil,
        reminders: [Habit.ReminderData]? = nil
    ) -> Habit {
        Habit(
            id: habit.id,
            userId: habit.userId,
            title: title ?? habit.title,
            emoji: emoji ?? habit.emoji,
            habitType: habitType ?? habit.habitType,
            timezone: habit.timezone,
            visibility: habit.visibility,
            visionGroupId: visionGroupId ?? habit.visionGroupId,
            createdAt: habit.createdAt,
            updatedAt: .now,
            schedule: schedule ?? habit.schedule,
            timer: timer ?? habit.timer,
            trackGoal: trackGoal ?? habit.trackGoal,
            recurrence: recurrence ?? habit.recurrence,
            reminders: reminders ?? habit.reminders
        )
    }

    private static func copy(_ occurrence: HabitOccurrence, progress: HabitOccurrence.ProgressData??) -> HabitOccurrence {
        HabitOccurrence(
            id: occurrence.id,
            habitId: occurrence.habitId,
            dayKey: occurrence.dayKey,
            startAt: occurrence.startAt,
            endAt: occurrence.endAt,
            updatedAt: .now,
            progress: progress ?? occurrence.progress
        )
    }
}

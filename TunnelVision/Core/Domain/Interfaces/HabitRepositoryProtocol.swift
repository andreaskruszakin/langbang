import Foundation

public protocol HabitRepositoryProtocol {

    
    func fetchScheduleHabits(userId: UUID) async throws -> [ScheduleHabitRow]
    func fetchHabitsHeader(ids: Set<UUID>) async throws -> [HabitHeaderRow]
    func fetchHabitsByUser(userIds: [UUID]) async throws -> [HabitHeaderRow]
    func fetchHabits(userId: UUID) async throws -> [HabitRow]


    func countHabits(userId: UUID) async throws -> Int
    func countHabitsInVision(userId: UUID, visionGroupId: UUID) async throws -> Int
    func fetchHabitsInVision(userId: UUID, visionGroupId: UUID) async throws -> [DBHabit]
    func migrateHabitsToVision(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int
    func fetchHabitVisionGroups(userId: UUID) async throws -> [HabitVisionGroupRow]
    func fetchHabitVisionGroups(habitIds: [UUID]) async throws -> [HabitVisionGroupRow]
    func fetchHabitStatuses(userIds: [UUID], dayKey: String) async throws -> [HabitStatusRow]
    func fetchHabitStatuses(userIds: [UUID], completed: Bool, startDate: String, endDate: String) async throws -> [HabitStatusRow]
    func fetchHabitsDoneToday(userId: UUID) async throws -> Int
    func fetchHabitBlockConfigs(habitId: UUID, active: Bool) async throws -> [HabitBlockConfigRow]
    func deleteHabitBlockConfigs(for habitId: UUID) async throws
    func insertHabitBlockConfigs(rows: [HabitBlockConfigRow]) async throws
    func fetchHabitFeedInProgress(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitFeedInProgressRow]
    func fetchHabitsLite(userId: UUID) async throws -> [HabitHeaderRow]
    func fetchHabitRecurrenceMeta(userId: UUID) async throws -> [HabitRecurrenceMetaRow]
    func fetchHabitRecurrenceDays(habitIds: [UUID]) async throws -> [HabitRecurrenceDayRow]
    func fetchHabitSettings(id: UUID) async throws -> HabitSettingsRow

    // Habit Occurrence
    func fetchHabitOccurrencesForReconciliation(userId: UUID, todayKey: String) async throws -> [HabitBlockingReconciliationRow]
    func upsertHabitOccurrenceLite(habitId: UUID, dayKey: String) async throws -> UUID
    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID?
    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrenceRow]
    func deleteHabitOccurrence(id: UUID) async throws
    func startHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date) async throws

    func upsertHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrenceRow
    func updateHabitOccurrenceTimes(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrenceRow
    func updateHabitOccurrenceEndAt(id: UUID, endAt: String) async throws
    func ensureOccurrence(habitId: UUID, dayKey: String) async throws -> UUID

    // Habit Progress
    func upsertHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool) async throws
    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitProgressRow]
    func fetchHabitProgressList(occurrenceId: UUID) async throws -> [DBHabitProgress]
    func updateHabitProgress(id: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> DBHabitProgress
    func insertHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> DBHabitProgress
    func deleteHabitProgress(occurrenceId: UUID) async throws
    func fetchHabitProgressId(occurrenceId: UUID) async throws -> UUID?
    // func updateHabitProgress(id: UUID, payload: [String: AnyCodable]) async throws
    func updateHabitProgress(id: UUID, payload: HabitProgressUpdatePayload) async throws
    func updateHabitProgress(id: UUID, payload: UpdateProg) async throws
    func insertHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, isSkipped: Bool, completedAt: String?) async throws
    func upsertHabitProgressParams(params: UpsertProgParams) async throws

    func fetchHabitTrackGoal(habitId: UUID) async throws -> HabitTrackGoalRow?
    func fetchHabitSchedule(habitId: UUID) async throws -> HabitScheduleRow?
    func fetchHabitReminder(habitId: UUID) async throws -> HabitReminderRow?
    func fetchAllCompletedHabits(userId: UUID) async throws -> [HabitCompletionRow]
    func fetchPublicHabits(userId: UUID) async throws -> [PublicHabitRow]
    func fetchHabitSchedules(habitIds: [String]) async throws -> [DBHabitSchedule]
    func fetchHabitTimers(habitIds: [String]) async throws -> [DBHabitTimer]
    func fetchHabitTrackGoals(habitIds: [String]) async throws -> [DBHabitTrackGoal]
    func fetchHabitRecurrences(habitIds: [String]) async throws -> [DBHabitRecurrence]
    func fetchHabitRecurrenceDays(habitIds: [String]) async throws -> [DBHabitRecurrenceDay]
    func fetchHabit(id: UUID) async throws -> HabitRow?
    func fetchDBHabit(id: UUID) async throws -> DBHabit?
    func insertHabit(payload: [String: AnyCodable]) async throws -> DBHabit
    func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws -> DBHabit
    func deleteHabit(id: UUID) async throws
    func upsertHabitSchedule(habitId: UUID, fromTime: String, toTime: String) async throws
    func upsertHabitTimer(habitId: UUID, seconds: Int) async throws
    func upsertHabitTrackGoal(habitId: UUID, goalValue: Int, goalUnit: String) async throws
    func upsertHabitRecurrence(habitId: UUID, frequency: String) async throws
    func replaceHabitRecurrenceDays(habitId: UUID, dows: [Int16]) async throws
    func upsertHabitReminder(habitId: UUID, atTime: String, enabled: Bool) async throws
    func deleteHabitReminder(habitId: UUID) async throws
    func deleteAuxiliaryRows(habitId: UUID, type: String) async throws
    func fetchHabitRecurrence(habitId: UUID) async throws -> HabitRecurrenceRow?
    func fetchHabitRecurrenceDays(habitId: UUID) async throws -> [HabitRecurrenceDayRow]
    func countHabitCompletions(habitId: UUID) async throws -> Int
    func fetchHabitTimer(habitId: UUID) async throws -> HabitTimerRow?
    func fetchHabitsAsFallback(userId: UUID) async throws -> [HabitRow]

    func queryInProgressRows(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [OccurrenceRow]
    func fetchCompletedDayKeys(userId: UUID, upToDayKey: String) async throws -> [String]

    func fetchCompletedDayKeysByHabit(habitId: UUID) async throws -> [String]
    func fetchHabitsPartial(targetUserId: UUID) async throws -> [HabitPartialRow]

    func fetchHabitOccurrenceEtag(habitId: UUID, dayKey: String) async throws -> Date?
    func fetchActiveTimerOccurrences(userId: UUID) async throws -> [TimerOccurrenceRow]

    func hasIncompleteHabits(visionId: UUID, targetUserId: UUID) async throws -> Bool

    func fetchHabitBlockingReconciliationRows(userId: UUID, todayKey: String) async throws -> [HabitBlockingReconciliationRow]
    func fetchHabitHeader(id: UUID) async throws -> HabitHeaderRow?
    func fetchHabitRecurrenceFrequency(habitId: UUID) async throws -> String?
    func fetchHabitCompletionsCount(habitId: UUID) async throws -> Int

    func fetchHabitForMomentum(id: UUID) async throws -> DBHabit?
    func fetchSkippedDayKeys(habitId: UUID) async throws -> [String]

    func clearHabitOccurrence(id: UUID) async throws

    func updateHabitProgressExtended(id: UUID, value: Double?, unit: String?, completed: Bool?, isSkipped: Bool?, completedAt: String?) async throws

    func insertHabitProgressExtended(occurrenceId: UUID, value: Double, unit: String, completed: Bool, isSkipped: Bool, completedAt: String?) async throws

    func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID?

    func updateSkipHabitProgress(id: UUID, payload: UpdateSkipProg) async throws

    func insertSkipHabitProgress(payload: InsertSkipProg) async throws

    func clearSkippedFlag(id: UUID) async throws

    func updateHabitOccurrence(id: UUID, payload: UpdateOcc) async throws
    func updateHabitOccurrence(id: UUID, startAt: String) async throws

    func resetHabitProgress(id: UUID, payload: ResetProgress) async throws
    func insertHabitOccurrence(payload: InsertOcc) async throws
    func updateCompleteHabitProgress(id: UUID, payload: UpdateCompleteProg) async throws

    func insertCompleteHabitProgress(payload: InsertCompleteProg) async throws

    func updateTrackHabitProgress(id: UUID, payload: UpdateTrackProg) async throws
    func insertTrackHabitProgress(payload: InsertTrackProg) async throws
    func fetchHabitTimezone(id: UUID) async throws -> String?

    func fetchProgressId(occurrenceId: UUID) async throws -> UUID?
    func fetchTrackGoalValue(habitId: UUID) async throws -> Int?
    func fetchHabitType(id: UUID) async throws -> String?
    
    func updateOccurrenceEndAt(id: UUID, endAt: String) async throws

    func fetchDBHabits(userId: UUID, limit: Int?) async throws -> [DBHabit]

}
